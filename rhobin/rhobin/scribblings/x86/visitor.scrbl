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

@title(~tag: "x86-visitor"){Instruction Visitors}

@docmodule(~open, rhobin/x86/visitor)

@doc(
  class InstructionVisitor():
    nonfinal
){
  A @tech(~key: "x86 visitor"){visitor} for instructions.
  @secref("x86-visitors") describes what its methods have in
  common, and @secref("x86-guide-reading") has examples.
}

@doc(
  method (v :: InstructionVisitor).instruction(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    bytes :: ImmutableBytes,
    mnemonic :: Symbol,
    operands :: List.of(Operand),
    encoding :: Encoding,
  )
){
  Visits an instruction:
  @itemlist(
    @item{The @rhombus(address) is where the instruction is,
    as given to the decoder.},

    @item{The @rhombus(bytes) are the ones that encode the
    instruction, so their length is its size.},

    @item{The @rhombus(mnemonic) names the instruction (see
    @secref("x86-mnemonics")).},

    @item{The @rhombus(operands) have the destination first
    (see @secref("x86-operand-order")).},

    @item{The @rhombus(encoding) describes how the
    instruction is encoded. The printers rely on it, for an
    instruction's suffix and prefixes, and for the
    @tech{exact} mode, as do @rhombus(fields) and
    @rhombus(symbolize).})
}

@doc(
  method (v :: InstructionVisitor).unknown(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    bytes :: ImmutableBytes,
  )
){
  Visits @rhombus(bytes) at the @rhombus(address) that do
  not decode as an instruction. @secref("x86-unknown") says
  when this happens, and how many bytes there are.
}
