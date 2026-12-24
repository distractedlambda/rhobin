#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/x86/decode open
      rhobin/x86/encoding open
      rhobin/x86/field open
      rhobin/x86/operand open
      rhobin/x86/register open
      rhobin/x86/text open
      rhobin/x86/visitor open
      rhombus open)

@(def x86_eval = make_rhombus_eval())

@examples(
  ~eval: x86_eval
  ~hidden:
    import rhobin/x86 open
)

@title(~tag: "x86-visitors"){Visitors}

@docmodule(~open, rhobin/x86/visitor)

A @deftech(~key: "x86 visitor"){visitor} is an instance of
@rhombus(InstructionVisitor, ~class), whose methods receive
the parts of an instruction. The decoder calls one of them
for each instruction, and returns what it returns. By
default, a method does nothing and returns @rhombus(#false).

For example, the following visitor extracts the targets of
calls. The decoder returns the result for every instruction,
so those that are not direct calls leave a @rhombus(#false):

@examples(
  ~eval: x86_eval
  ~defn:
    class CallTargets():
      extends InstructionVisitor
      override method instruction(address, bytes, mnemonic, operands, encoding):
        match operands
        | [Relative(target)] when mnemonic == #'call: target
        | ~else: #false
  ~repl:
    decode_all(
      #"\x55\xE8\x00\x01\x00\x00\xFF\xD0\x5D\xE8\xF2\xFF\xFF\xFF",
      CallTargets(),
      ~address: 0x1000)
)

@doc(
  class InstructionVisitor():
    nonfinal
  method (v :: InstructionVisitor).instruction(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    bytes :: ImmutableBytes,
    mnemonic :: Symbol,
    operands :: List.of(Operand),
    encoding :: Encoding,
  )
){
  Visits an instruction at @rhombus(address), which
  @rhombus(bytes) encode, and whose size is therefore the
  length of @rhombus(bytes).

  The @rhombus(mnemonic) is the instruction's mnemonic as a
  symbol, as LLVM's Intel syntax spells it (such as
  @rhombus(#'mov), @rhombus(#'vfmadd213sd), or
  @rhombus(#'fucompi)), which never includes an AT&T size
  suffix; nor does it reflect the predicate aliases of
  @secref("x86-printing"), so a @tt{cmpeqps} has the
  mnemonic @rhombus(#'cmpps). Since many encodings share a
  mnemonic (and the same mnemonic can even name unrelated
  instructions, as @tt{movsd} does), the types and sizes of
  the operands distinguish them.

  The @rhombus(operands) are @rhombus(Operand, ~annot)s, in
  Intel's order (that is, with the destination first),
  including the implicit ones that LLVM shows (such as the
  @tt{%st(0)} of an x87 instruction, or the memory operands
  of a string instruction). An implicit shift count of 1 is
  an @rhombus(Immediate, ~class) of size @rhombus(0), which
  is not printed.

  The @rhombus(encoding) describes the encoding, as an
  @rhombus(Encoding, ~class). Printing relies on it (for an
  instruction's suffix and prefixes, and for exact
  printing), as do @rhombus(fields) and @rhombus(symbolize).

  The arguments are the parts of a single instruction. A
  program that calls a visitor itself, such as to print an
  instruction after replacing some of its operands, should
  change nothing but the operands, in the ways that
  @rhombus(symbolize) does; a printer does not check that
  the @rhombus(mnemonic), @rhombus(operands), and
  @rhombus(encoding) correspond to the @rhombus(bytes).

  @examples(
    ~eval: x86_eval
    ~defn:
      class ShowParts():
        extends InstructionVisitor
        override method instruction(address, bytes, mnemonic, operands, encoding):
          [mnemonic, operands, encoding.operand_size]
    ~repl:
      decode(#"\x48\x8B\x44\x24\x08", ShowParts())
      decode(#"\xD1\xE0", ShowParts())
  )
}

@doc(
  method (v :: InstructionVisitor).unknown(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    bytes :: ImmutableBytes,
  )
){
  Visits @rhombus(bytes) at @rhombus(address) that do not
  decode as an instruction: an undefined or unsupported
  opcode, an instruction that is invalid as encoded, or an
  instruction cut short by the end of the bytes (see
  @secref("x86-decoding")).
}
