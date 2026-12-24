#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/decode open
      rhobin/aarch64/text open
      rhobin/aarch64/visitor open
      rhombus open)

@(def aarch64_eval = make_rhombus_eval())

@examples(
  ~eval: aarch64_eval
  ~hidden:
    import rhobin/aarch64 open
)

@title(~tag: "aarch64-decoding"){Decoding}

@docmodule(~open, rhobin/aarch64/decode)

@doc(
  fun decode(
    word :: Int.in(0, 0xFFFFFFFF),
    visitor :: InstructionVisitor,
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0
  )
){
  Decodes the instruction that @rhombus(word) encodes, calls
  the matching method of the @rhombus(visitor), and returns
  its result (whatever it is, including @rhombus(#false)).
  Decoding with a @rhombus(TextPrinter, ~class) therefore
  disassembles a word.

  The instruction is decoded as if it were at
  @rhombus(address), which is what its PC-relative operands
  (if any) are relative to. Like the processor, the decoder
  computes their targets modulo 2@superscript{64}; a branch
  backward from address @rhombus(0), for instance, targets
  @rhombus(0xFFFFFFFFFFFFFFFC).

  Decoding never fails: a @rhombus(word) that is
  unallocated, or that encodes an instruction which this
  library does not know, is visited by
  @rhombus(InstructionVisitor.unknown). So are words that
  LLVM's disassembler rejects, even when the Arm
  architecture assigns them a meaning (such as a memory copy
  whose registers are not distinct); in effect, the words
  that are visited by @rhombus(InstructionVisitor.instruction)
  are exactly those that LLVM's disassembler accepts.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      decode(0xD65F03C0, TextPrinter())
      decode(0x17FFFFFF, TextPrinter(), ~address: 0x1000)
      decode(0x17FFFFFF, TextPrinter())
      decode(0x00010000, TextPrinter())
  )

  @margin_note{The decoder builds its tables of SVE and SME
  encodings the first time that it decodes a word from
  either part of the encoding space, which takes a few tens
  of milliseconds.}
}

@doc(
  fun decode_all(
    bstr :: Bytes,
    visitor :: InstructionVisitor,
    ~start: start :: Nat = 0,
    ~end: end :: Nat = bstr.length(),
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0
  ) :: List
){
  Decodes the little-endian @tech{words} of @rhombus(bstr)
  from @rhombus(start) up to @rhombus(end), as by
  @rhombus(decode), and returns a list of the results of the
  @rhombus(visitor)'s methods. The first word is at
  @rhombus(address), and each subsequent word is 4 bytes
  further on (modulo 2@superscript{64}). A partial word at
  the end of the range (i.e., when the length of the range
  is not a multiple of 4) is left out, so that a caller can
  present the remaining bytes as data.

  It is an error for @rhombus(start) to exceed
  @rhombus(end), or for @rhombus(end) to exceed the length
  of @rhombus(bstr).

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def code = #"\x1F\x20\x03\xD5\xC0\x03\x5F\xD6\x00\x00"
      decode_all(code, TextPrinter())
  )
}
