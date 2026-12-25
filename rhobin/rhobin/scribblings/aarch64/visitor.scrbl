#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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
  enum Quirk
  | noncanonical
  | unpredictable
){
  Something unusual about the encoding of an instruction.

  @itemlist(
    @item{@rhombus(#'noncanonical): the @tech{word} has bits
    that the instruction ignores, but that differ from what
    they should be. The text of the instruction therefore
    assembles to a different word, which is the
    @deftech{canonical encoding} of the same instruction.},

    @item{@rhombus(#'unpredictable): the behavior of the
    instruction is @tt{CONSTRAINED UNPREDICTABLE}. LLVM's
    assembler refuses to assemble many of these
    instructions, and its disassembler warns about others.})

  The operands of an instruction with a quirk are decoded as
  usual, for visitors that want to inspect them. The
  printers can treat it differently, though (see
  @secref("aarch64-text-reassembly")).

  These are examples of each:

  @table(
    [@elem{Quirk}, @elem{Example}],
    [@rhombus(#'noncanonical), @elem{an exclusive load whose unused register field is not all ones}],
    ["", @elem{a logical immediate with ignored bits set in its rotation}],
    ["", @elem{an @tt{fcmp} with zero whose unused register field is not zero}],
    ["", @elem{an Advanced SIMD element insertion with ignored bits set in its source index}],
    [@rhombus(#'unpredictable), @elem{an @tt{ldp} that loads the same register twice}],
    ["", @elem{a load with writeback whose base is also the transfer register}],
    ["", @elem{a store-exclusive whose status register is also its source or base}],
  )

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
      decode(0xC8407C20, QuirkVisitor())
      decode(0xA9400020, QuirkVisitor())
      decode(0xD65F03C0, QuirkVisitor())
  )
}

@doc(
  class InstructionVisitor():
    nonfinal
){
  A @tech(~key: "AArch64 visitor"){visitor} for
  instructions. The decoder calls one of its two methods for
  each @tech{word}, and returns the method's result.
  @secref("aarch64-visitors") describes what the arguments
  mean in general.
}

@doc(
  method (iv :: InstructionVisitor).instruction(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    word :: Int.in(0, 0xFFFFFFFF),
    opcode :: Symbol,
    operands :: List.of(Operand),
    quirk :: maybe(Quirk)
  )
){
  Visits the instruction that the @rhombus(word) at the
  @rhombus(address) encodes.

  The @rhombus(quirk) is @rhombus(#false) for an ordinary
  encoding.
}

@doc(
  method (iv :: InstructionVisitor).unknown(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    word :: Int.in(0, 0xFFFFFFFF)
  )
){
  Visits a @rhombus(word) at the @rhombus(address) that does
  not encode an instruction that this library knows (see
  @secref("aarch64-coverage")).
}
