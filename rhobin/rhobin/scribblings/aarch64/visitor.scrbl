#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/decode open
      rhobin/aarch64/operand open
      rhobin/aarch64/text open
      rhobin/aarch64/visitor open
      rhombus open:
        except: Name)

@(def aarch64_eval = make_rhombus_eval())

@examples(
  ~eval: aarch64_eval
  ~hidden:
    import rhobin/aarch64 open
)

@title(~tag: "aarch64-visitor"){Instruction Visitors}

@docmodule(~open, rhobin/aarch64/visitor)

@doc(
  class InstructionVisitor():
    nonfinal
  method (iv :: InstructionVisitor).instruction(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    word :: Int.in(0, 0xFFFFFFFF),
    opcode :: Symbol,
    operands :: List.of(Operand),
    quirk :: maybe(Quirk)
  )
  method (iv :: InstructionVisitor).unknown(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    word :: Int.in(0, 0xFFFFFFFF)
  )
){
  A @tech(~key: "AArch64 visitor"){visitor} for
  instructions. For each @tech{word} that it decodes, the
  decoder calls the @rhombus(InstructionVisitor.instruction)
  method if the @rhombus(word) encodes an instruction, and
  @rhombus(InstructionVisitor.unknown) if it does not encode
  one that this library knows, and it returns what the
  method does. By default, both methods do nothing and
  return @rhombus(#false). The annotations that are shown
  for the arguments are those of the arguments that the
  decoder passes, and that the printers require; the methods
  of @rhombus(InstructionVisitor, ~class) itself accept
  anything.

  The @rhombus(opcode) is the architectural mnemonic of the
  instruction as a symbol (such as @rhombus(#'add),
  @rhombus(#'ubfm), @rhombus(#'ldaddal), @rhombus(#'umov),
  or @rhombus(#'fmlallbb)), and never that of an alias; an
  @tt{orr} that prints as @tt{mov}, for instance, still has
  the opcode @rhombus(#'orr). The conditional branches are
  the exception, since their mnemonics include their
  conditions: their opcodes are @rhombus(#'#{b.cond}) and
  @rhombus(#'#{bc.cond}), and their first operand is the
  @rhombus(Cond, ~class).

  The @rhombus(operands) are in the order of the
  instruction's architectural assembly syntax (that is, as
  it prints without aliases); a shift or extension, for
  instance, follows the register that it modifies. An opcode
  alone does not determine an encoding, since many encodings
  share a mnemonic; instead, the types of the operands
  distinguish them (e.g., an @tt{add} with an
  @rhombus(Imm, ~class), with a shifted register, or with an
  extended register, or an @tt{ldr} with each of the
  addressing modes of @secref("aarch64-memory")). In
  general, an instruction's opcode and operands determine
  its encoding up to the bits that it ignores, which the
  @rhombus(quirk) accounts for.

  The @rhombus(quirk) is anything unusual about the
  encoding, or @rhombus(#false) for an ordinary encoding.

  A program can call the methods of a visitor (such as a
  printer) itself, but nothing then checks that the opcode,
  operands, and quirk correspond to the word; in particular,
  printing them may produce text that does not assemble to
  the @rhombus(word), or that does not assemble at all.
}

@doc(
  enum Quirk
  | noncanonical
  | unpredictable
){
  Something unusual about the encoding of an instruction:

  @itemlist(
    @item{@rhombus(#'noncanonical): the word has bits that
    the instruction ignores (such as bits that should be
    zero, or one, and are not), so that the text of the
    instruction assembles to a different word, which is the
    @italic{canonical} encoding of the same instruction.
    Examples include an exclusive load whose unused register
    field is not all ones, a logical immediate with ignored
    bits set in its rotation, an @tt{fcmp} with zero whose
    unused register field is not zero, and an Advanced SIMD
    element insertion with ignored bits set in its source
    index. An exact printer (see
    @rhombus(TextPrinter, ~class)) produces @tt{.inst} for
    such an instruction, whose operands are nonetheless as
    usual.},

    @item{@rhombus(#'unpredictable): the behavior of the
    instruction is @tt{CONSTRAINED UNPREDICTABLE} (such as
    an @tt{ldp} that loads the same register twice, a load
    with writeback whose base is also the transfer register,
    or a store-exclusive whose status register is also its
    source or base). LLVM's assembler refuses to assemble
    many of these instructions, and its disassembler warns
    about others. Such an instruction always prints as
    @tt{.inst}, but its operands are still decoded, for
    visitors that want to inspect them.})

  @examples(
    ~eval: aarch64_eval
    ~defn:
      class QuirkVisitor():
        extends InstructionVisitor
        override method instruction(
          address, word, opcode, operands, quirk
        ):
          [opcode, quirk]
    ~repl:
      def ldxr = 0xC8407C20
      decode(ldxr, QuirkVisitor())
      decode(ldxr, TextPrinter())
      decode(ldxr, TextPrinter(~exact: #true))
      def ldp = 0xA9400020
      decode(ldp, QuirkVisitor())
      decode(ldp, TextPrinter())
  )
}
