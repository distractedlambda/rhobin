#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/x86/decode open
      rhobin/x86/encoding open
      rhobin/x86/field open
      rhobin/x86/operand open
      rhobin/x86/text open
      rhobin/x86/visitor open
      rhombus open)

@(def x86_eval = make_rhombus_eval())

@examples(
  ~eval: x86_eval
  ~hidden:
    import rhobin/x86 open
)

@title(~tag: "x86-symbolization"){Fields and Symbolization}

@docmodule(~open, rhobin/x86/field)

A disassembler that knows an object's symbols and
relocations can present the values that refer to them
symbolically, by replacing an instruction's @deftech{fields}
(the parts of its encoding that a relocation can modify)
with @rhombus(Symbolic, ~class) expressions. An instruction
has up to three fields, as @rhombus(fields) reports them: a
displacement (or the memory offset of a @tt{movabs}), an
immediate (or the offset of a relative branch), and the
second immediate of @tt{enter}, @tt{extrq}, and
@tt{insertq}. A client maps a relocation at offset
@italic{k} in an instruction to the field at offset
@italic{k}, if there is one, and replaces the field with
@rhombus(symbolize), before it prints the instruction.

The text of a @rhombus(Symbolic, ~class) is printed
verbatim, so it must be whatever LLVM's assembler expects in
that position, including any relocation specifier (such as
@tt{@"@"PLT}, @tt{@"@"GOTPCREL}, or @tt{@"@"TPOFF}).
Moreover, the expression of a PC-relative field (a relative
branch's offset, or the displacement of a RIP-relative
memory operand) stands for the target itself, as in
@tt{callq foo@"@"PLT} or @tt{movq foo@"@"GOTPCREL(%rip),
%rax}, and the assembler computes the field from the
target's distance to the @italic{end} of the instruction,
whereas an ELF relocation's addend is relative to the field
itself. It is up to the client to account for the
difference: a relocation with the addend @italic{a} at
offset @italic{k} in an instruction of @italic{n} bytes
corresponds to an expression with the addend @italic{a} +
(@italic{n} - @italic{k}), so that the usual
@tt{R_X86_64_PLT32} with the addend @rhombus(-4) in the last
four bytes of a @tt{call} becomes just @tt{foo@"@"PLT},
while an @tt{R_X86_64_PC32} in the displacement of an
instruction that ends with a 4-byte immediate needs the
addend @rhombus(-8) to become just @tt{foo}. An expression
for an absolute field takes the relocation's addend as it
is.

For example, the following visitor prints instructions with
an expression in place of one of their fields:

@examples(
  ~eval: x86_eval
  ~defn:
    class SymbolizingPrinter(
      printer :: TextPrinter,
      which,
      text,
      ~relocated: relocated = #true,
    ):
      extends InstructionVisitor
      override method instruction(address, bytes, mnemonic, operands, encoding):
        match symbolize(operands, encoding, which, Symbolic(text), ~relocated: relocated)
        | ops :: List: printer.instruction(address, bytes, mnemonic, ops, encoding)
        | ~else: #false
  ~repl:
    def call = #"\xE8\x00\x00\x00\x00"
    decode(call, SymbolizingPrinter(TextPrinter(), #'relative, "foo@PLT"))
    def load = #"\x48\x8B\x05\x00\x00\x00\x00"
    decode(load, SymbolizingPrinter(TextPrinter(), 3, "foo@GOTPCREL"))
    def intel = TextPrinter(~syntax: #'intel)
    decode(load, SymbolizingPrinter(intel, 3, "foo@GOTPCREL"))
    decode(#"\xB8\x00\x00\x00\x00", SymbolizingPrinter(intel, #'immediate, "sym"))
)

The width of a field is not part of the text, so an
assembler chooses it for a symbolic expression by its own
rules, which do not always agree with the original encoding.
LLVM's assembler makes a symbolic displacement 4 bytes wide,
ignoring @tt{{disp8}} (and with EVEX, it does not scale
one); it encodes an arithmetic instruction with the
accumulator and a symbolic immediate in the general form
(@tt{0x81}) rather than in the short one (@tt{0x05} for
@tt{addl}, and so on); and it picks the 1-byte form of an
instruction that also has a 4-byte one (such as @tt{pushq},
@tt{imull}, the @tt{0x83} forms of @tt{addl} and the like,
and @tt{jmp} and the conditional jumps) only for an
expression that it can resolve itself, and that fits (such
as a label in range of a branch), but widens the field for
an expression that it leaves to a relocation (such as an
undefined symbol). Where the original field is 1 byte wide,
on the other hand, and the instruction has no other form (as
for @tt{movb $sym, %al}, @tt{int}, a shift count, or
@tt{loop}), the assembler keeps it 1 byte wide, with a
1-byte relocation.

So that the @tech{exact} text of a symbolized instruction
still reproduces the original bytes (with a relocation in
place of the field), @rhombus(symbolize) refuses (producing
@rhombus(#false)) to put an expression where LLVM's
assembler would not keep the field: in a 1-byte
displacement, in the immediate of the short form of an
arithmetic instruction with the accumulator, and, for an
expression that is @rhombus(~relocated), in a 1-byte field
that has a wider form. A client that gets @rhombus(#false)
can keep the field numeric, and express its relocation some
other way (such as with a @tt{.reloc} directive).

@examples(
  ~eval: x86_eval
  ~repl:
    def exact = TextPrinter(~exact: #true)
    def push = #"\x6A\x05"
    decode(push, SymbolizingPrinter(exact, #'immediate, "sym"))
    decode(push, SymbolizingPrinter(exact, #'immediate, "k", ~relocated: #false))
    def add = #"\x81\xC0\x00\x00\x00\x00"
    decode(add, exact)
    decode(add, SymbolizingPrinter(exact, #'immediate, "sym"))
)

@margin_note{LLVM's assembler also encodes a @tt{push} of a
symbolic immediate in Intel syntax outside 64-bit mode with
a 16-bit operand size (as @tt{pushw}), and no Intel text
leads it to the 32-bit form; so such an instruction prints
as @tt{.byte} in the @tech{exact} mode, and its
@tech{natural} text reassembles to a different instruction.}

@doc(
  fun fields(
    operands :: List.of(Operand),
    encoding :: Encoding,
  ) :: List.of(Field)
){
  Produces the @tech{fields} of an instruction with the
  given @rhombus(operands) and @rhombus(encoding), in order
  of offset (a displacement, then an immediate, then a
  second immediate). The immediate of an instruction with a
  relative branch target is the @rhombus(#'relative) field;
  any other immediate is an @rhombus(#'immediate) field,
  whether it is a value or a shift count, except for an
  @tt{is4} immediate, which names a register, and so is not
  a field at all.

  @examples(
    ~eval: x86_eval
    ~defn:
      class FieldFinder():
        extends InstructionVisitor
        override method instruction(address, bytes, mnemonic, operands, encoding):
          fields(operands, encoding)
    ~repl:
      decode(#"\xE8\x00\x00\x00\x00", FieldFinder())
      decode(#"\xC7\x80\x00\x01\x00\x00\x78\x56\x34\x12", FieldFinder())
      decode(#"\x48\x89\xE5", FieldFinder())
  )
}

@doc(
  class Field(kind :: FieldKind, offset :: Nat, size :: Nat)
  enum FieldKind
  | displacement
  | immediate
  | immediate2
  | relative
){
  A @tech{field} of an instruction's encoding: its
  @rhombus(kind), and its @rhombus(offset) and
  @rhombus(size) in bytes within the instruction. The kinds
  are the displacement of a memory operand, or the memory
  offset of a @tt{movabs} (@rhombus(#'displacement)); an
  immediate (@rhombus(#'immediate)); the second immediate of
  @tt{enter}, @tt{extrq}, or @tt{insertq}
  (@rhombus(#'immediate2)); and the offset of a relative
  branch (@rhombus(#'relative)), whose size is 1, 2, or 4.
}

@doc(
  fun symbolize(
    operands :: List.of(Operand),
    encoding :: Encoding,
    which :: FieldKind || Nat,
    sym :: Symbolic,
    ~relocated: relocated :: Any.to_boolean = #false,
  ) :: maybe(List.of(Operand))
){
  Produces a list like the @rhombus(operands) of an
  instruction with the given @rhombus(encoding), but with
  @rhombus(sym) in place of the value of a @tech{field},
  which @rhombus(which) selects by kind or by offset, or
  @rhombus(#false) if LLVM's assembler would not keep the
  field's size with an expression in it, as described above.
  The @rhombus(relocated) argument says whether
  @rhombus(sym) is an expression that the assembler leaves
  to a relocation (such as an undefined symbol, or one in
  another section), as it is for a field that a relocation
  applies to, or one that it resolves itself (such as a
  label at a branch's target in the same section), which is
  assumed if @rhombus(relocated) is @rhombus(#false), and
  which keeps a 1-byte field 1 byte wide as long as its
  value fits.

  More specifically, a @rhombus(#'displacement) replaces the
  displacement of the instruction's memory operand (but not
  that of a string instruction's implicit operand, which has
  none), an @rhombus(#'immediate) the first
  @rhombus(Immediate, ~class) operand, an
  @rhombus(#'immediate2) the second, and a
  @rhombus(#'relative) the @rhombus(Relative, ~class)
  target. The result goes with the same @rhombus(encoding)
  (and with the same bytes, when it is printed), and further
  fields can be symbolized in turn.

  It is an error for the instruction to have no field that
  @rhombus(which) selects.

  Printing treats a symbolic value as unknown; that is, no
  choice that depends on a value (such as a predicate alias,
  or the shorter form that a small number would make LLVM's
  assembler choose) is made for one that a
  @rhombus(Symbolic, ~class) stands for. In the @tech{exact}
  mode, the text of an instruction with the result as its
  operands includes @rhombus(sym) unless it prints as
  @tt{.byte} (which it does only where the original
  instruction does, apart from the Intel-syntax @tt{push}
  noted above); since a symbolic value rules out the
  alternatives that depend on a number, a symbolized
  instruction can even print exactly where the original
  cannot (as can an @tt{addl} of a small number in the
  @tt{0x81} form).

  @examples(
    ~eval: x86_eval
    ~repl:
      def store = #"\xC7\x80\x00\x01\x00\x00\x78\x56\x34\x12"
      decode(store, SymbolizingPrinter(TextPrinter(), 6, "sym"))
      decode(store, SymbolizingPrinter(TextPrinter(), #'displacement, "tab"))
      decode(#"\x8B\x40\x08", SymbolizingPrinter(TextPrinter(), #'displacement, "tab"))
  )
}

@doc(
  fun rip_target(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    size :: Nat,
    operands :: List.of(Operand),
  ) :: maybe(Nat)
){
  Produces the absolute address that the RIP-relative memory
  operand of an instruction refers to, where the instruction
  is at @rhombus(address), takes @rhombus(size) bytes, and
  has the given @rhombus(operands) (i.e., the address of the
  end of the instruction plus the displacement, modulo
  2@superscript{64}), or @rhombus(#false) if it has none, or
  if the displacement is a @rhombus(Symbolic, ~class). A
  memory operand relative to @tt{%eip} (with an address-size
  prefix in 64-bit mode) counts as well, with the address
  modulo 2@superscript{32}, as the processor computes it.

  @examples(
    ~eval: x86_eval
    ~defn:
      class RipTargets():
        extends InstructionVisitor
        override method instruction(address, bytes, mnemonic, operands, encoding):
          rip_target(address, bytes.length(), operands)
    ~repl:
      def load = #"\x48\x8B\x05\x10\x00\x00\x00"
      decode(load, TextPrinter())
      decode(load, RipTargets(), ~address: 0x1000)
  )
}
