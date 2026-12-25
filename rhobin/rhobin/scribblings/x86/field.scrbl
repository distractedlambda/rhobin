#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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
relocations can show the values that refer to them as
symbolic expressions. For a relocation at offset @italic{k}
in an instruction, it finds the field at offset @italic{k}
with @rhombus(fields), and replaces the field's value with
@rhombus(symbolize), before it prints the instruction.
@secref("x86-guide-symbols") has an example.

@//=============================================================================
@section(~tag: "x86-fields"){Fields}

A @deftech(~key: "x86 field"){field} is a part of an
instruction's encoding that a relocation can modify. An
instruction has up to three.

@doc(
  enum FieldKind
  | displacement
  | immediate
  | immediate2
  | relative
){
  A kind of @tech(~key: "x86 field"){field}:

  @table(
    [@elem{Kind}, @elem{Field}],
    [@rhombus(#'displacement), @elem{the displacement of a memory operand, or the memory offset of a @tt{movabs}}],
    [@rhombus(#'immediate), @elem{an immediate, whether it is a value or a shift count}],
    [@rhombus(#'immediate2), @elem{the second immediate of @tt{enter}, @tt{extrq}, or @tt{insertq}}],
    [@rhombus(#'relative), @elem{the offset of a relative branch}],
  )

  An @tt{is4} immediate is not a field, since it names a
  register.
}

@doc(
  class Field(kind :: FieldKind, offset :: Nat, size :: Nat)
){
  A @tech(~key: "x86 field"){field} of an instruction: its
  @rhombus(kind), its @rhombus(offset) from the start of the
  instruction, and its @rhombus(size), both in bytes. The
  size of a @rhombus(#'relative) field is 1, 2, or 4.
}

@doc(
  fun fields(
    operands :: List.of(Operand),
    encoding :: Encoding,
  ) :: List.of(Field)
){
  Returns the @tech(~key: "x86 field"){fields} of the
  instruction with the given @rhombus(operands) and
  @rhombus(encoding), in order of offset: the displacement,
  then the immediate or the offset of the branch, then the
  second immediate.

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

@//=============================================================================
@section(~tag: "x86-symbolizing"){Symbolization}

@doc(
  fun symbolize(
    operands :: List.of(Operand),
    encoding :: Encoding,
    which :: FieldKind || Nat,
    sym :: Symbolic,
    ~relocated: relocated :: Any.to_boolean = #false,
  ) :: maybe(List.of(Operand))
){
  Returns a list like the @rhombus(operands) of the
  instruction with the given @rhombus(encoding), but with
  @rhombus(sym) in place of the value of a
  @tech(~key: "x86 field"){field}. The result is
  @rhombus(#false) if LLVM's assembler would not keep the
  size of the field with an expression in it (see
  @secref("x86-symbolic-widths")).

  The other arguments are:
  @itemlist(
    @item{@rhombus(which) selects the field, by its kind or
    its offset. It is an error for the instruction not to
    have that field.},

    @item{@rhombus(relocated) says whether the assembler
    leaves the expression to a relocation, as it does for an
    undefined symbol, or one in another section. It should
    be true for a field that a relocation applies to. If it
    is @rhombus(#false), the assembler is assumed to resolve
    the expression itself, as it does for a label at a
    branch's target in the same section.})

  The kind of the field determines what is replaced:

  @table(
    [@elem{Kind}, @elem{Replaced}],
    [@rhombus(#'displacement), @elem{the displacement of the memory operand}],
    [@rhombus(#'immediate), @elem{the value of the first @rhombus(Immediate, ~class)}],
    [@rhombus(#'immediate2), @elem{the value of the second @rhombus(Immediate, ~class)}],
    [@rhombus(#'relative), @elem{the target of the @rhombus(Relative, ~class)}],
  )

  The result goes with the same @rhombus(encoding), and with
  the same bytes when it is printed. Its other fields can be
  symbolized in turn.

  The following visitor prints an instruction with an
  expression in place of one of its fields:

  @examples(
    ~eval: x86_eval
    ~defn:
      class Symbolizer(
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
      def store = #"\xC7\x80\x00\x01\x00\x00\x78\x56\x34\x12"
      decode(store, Symbolizer(TextPrinter(), 6, "sym"))
      decode(store, Symbolizer(TextPrinter(), #'displacement, "tab"))
      decode(#"\x8B\x40\x08", Symbolizer(TextPrinter(), #'displacement, "tab"))
  )
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-symbolic-expressions"){Expressions and Addends}

The text of a @rhombus(Symbolic, ~class) is printed
verbatim, so it must be whatever LLVM's assembler expects in
that position, including any relocation specifier (such as
@tt{@"@"PLT}, @tt{@"@"GOTPCREL}, or @tt{@"@"TPOFF}).

What the expression stands for depends on the field:
@itemlist(
  @item{For an absolute field, it is the value of the field,
  so it takes a relocation's addend as it is.},

  @item{For a PC-relative field, it is the target itself.
  The assembler computes the field from the target's
  distance to the @italic{end} of the instruction. Such a
  field is the offset of a relative branch, or the
  displacement of a RIP-relative memory operand.})

@examples(
  ~eval: x86_eval
  ~repl:
    def intel = TextPrinter(~syntax: #'intel)
    decode(#"\xB8\x00\x00\x00\x00", Symbolizer(intel, #'immediate, "sym"))
    def call = #"\xE8\x00\x00\x00\x00"
    decode(call, Symbolizer(TextPrinter(), #'relative, "foo@PLT"))
    def load = #"\x48\x8B\x05\x00\x00\x00\x00"
    decode(load, Symbolizer(TextPrinter(), 3, "foo@GOTPCREL"))
    decode(load, Symbolizer(intel, 3, "foo@GOTPCREL"))
)

The addend of a PC-relative ELF relocation, in contrast, is
relative to the field, so a client must account for the
difference. A relocation with the addend @italic{a}, at
offset @italic{k} in an instruction of @italic{n} bytes,
corresponds to an expression with the addend @italic{a} +
(@italic{n} - @italic{k}). For example:
@itemlist(
  @item{An @tt{R_X86_64_PLT32} with the addend @rhombus(-4),
  in the last four bytes of a @tt{call}, becomes just
  @tt{foo@"@"PLT}. This is the usual case.},

  @item{An @tt{R_X86_64_PC32} in the displacement of an
  instruction that ends with a 4-byte immediate needs the
  addend @rhombus(-8) to become just @tt{foo}.})

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-symbolic-widths"){Field Widths}

The text of an instruction does not say how wide a field is.
For a number, an assembler picks a width that fits. For a
symbolic expression, it goes by other rules, which do not
always agree with the original encoding. LLVM's assembler
does the following:
@itemlist(
  @item{@bold{Displacements.} A symbolic displacement is
  always 4 bytes wide. The @tt{{disp8}} prefix is ignored,
  and with EVEX, the displacement is not scaled.},

  @item{@bold{Arithmetic with the accumulator.} A symbolic
  immediate leads to the general form of the instruction
  (such as @tt{0x81} for @tt{addl}), not to the short one
  (such as @tt{0x05}).},

  @item{@bold{Fields with a wider form.} Some instructions
  have both a form with a 1-byte field and one with a 4-byte
  field, such as @tt{pushq}, @tt{imull}, the @tt{0x83} forms
  of @tt{addl} and the like, @tt{jmp}, and the conditional
  jumps. The 1-byte form is used only for an expression that
  the assembler can resolve itself, and that fits, such as a
  label in range of a branch. An expression that is left to
  a relocation gets the wider form.},

  @item{@bold{Other 1-byte fields.} Where an instruction has
  no wider form, as for @tt{movb $sym, %al}, @tt{int}, a
  shift count, or @tt{loop}, the field stays 1 byte wide,
  with a 1-byte relocation.})

The @tech{exact} text of a symbolized instruction should
still reproduce the original bytes, with a relocation in
place of the field. Therefore, @rhombus(symbolize) returns
@rhombus(#false) for:
@itemlist(
  @item{a 1-byte displacement;},

  @item{the immediate of the short form of an arithmetic
  instruction with the accumulator; and},

  @item{a 1-byte field that has a wider form, if the
  expression is @rhombus(~relocated).})

A client that gets @rhombus(#false) can keep the number, and
express its relocation some other way, such as with a
@tt{.reloc} directive.

@examples(
  ~eval: x86_eval
  ~repl:
    def exact = TextPrinter(~exact: #true)
    def push = #"\x6A\x05"
    decode(push, Symbolizer(exact, #'immediate, "sym"))
    decode(push, Symbolizer(exact, #'immediate, "k", ~relocated: #false))
)

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-symbolic-printing"){Printing Symbolized Instructions}

A printer treats a symbolic value as unknown, so it makes no
choice that depends on a value, such as to use a predicate
alias, or to rule out an encoding because a small number
would have a shorter one.

In the @tech{exact} mode, a symbolized instruction is
therefore printed as @tt{.byte} only if the original is,
with one exception (below). The converse does not hold,
since an instruction can have exact text only once it is
symbolized. An @tt{addl} of a small number in the @tt{0x81}
form is an example:

@examples(
  ~eval: x86_eval
  ~repl:
    def add = #"\x81\xC0\x00\x00\x00\x00"
    decode(add, exact)
    decode(add, Symbolizer(exact, #'immediate, "sym"))
)

The exception is a @tt{push} of a symbolic immediate in
Intel syntax, outside 64-bit mode. LLVM's assembler encodes
it with a 16-bit operand size (as @tt{pushw}), and no Intel
text leads to the 32-bit form. Such an instruction is
printed as @tt{.byte} in the @tech{exact} mode, and its
@tech{natural} text reassembles to a different instruction.

@//=============================================================================
@section(~tag: "x86-rip-relative"){RIP-Relative Addresses}

@doc(
  fun rip_target(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    size :: Nat,
    operands :: List.of(Operand),
  ) :: maybe(Nat)
){
  Returns the absolute address that the RIP-relative memory
  operand of an instruction refers to. The instruction is at
  the @rhombus(address), takes @rhombus(size) bytes, and has
  the given @rhombus(operands).

  The result is the address of the end of the instruction
  plus the displacement, modulo 2@superscript{64}. For an
  operand relative to @tt{%eip} (as with an address-size
  prefix in 64-bit mode), it is modulo 2@superscript{32}, as
  the processor computes it.

  The result is @rhombus(#false) if the instruction has no
  such operand, or if the displacement is a
  @rhombus(Symbolic, ~class).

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
