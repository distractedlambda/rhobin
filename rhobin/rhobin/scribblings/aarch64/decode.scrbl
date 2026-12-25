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
  Decodes a @tech{word}, calls the matching method of the
  @rhombus(visitor), and returns its result (whatever it is,
  including @rhombus(#false)).

  The instruction is decoded as if it were at the
  @rhombus(address), which is what its PC-relative operands
  (if any) are relative to. Their targets are computed
  modulo 2@superscript{64}, so a branch from address
  @rhombus(0) to the word before it targets
  @rhombus(0xFFFFFFFFFFFFFFFC).

  Decoding never fails. A word that does not encode an
  instruction is visited by
  @rhombus(InstructionVisitor.unknown), as is one that this
  library does not know (see @secref("aarch64-coverage")).

  @examples(
    ~eval: aarch64_eval
    ~repl:
      decode(0xD65F03C0, TextPrinter())
      decode(0x17FFFFFF, TextPrinter(), ~address: 0x1000)
      decode(0x17FFFFFF, TextPrinter())
      decode(0x00010000, TextPrinter())
  )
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
  Decodes the little-endian @tech{words} of a byte string,
  as by @rhombus(decode), and returns a list of the results
  of the @rhombus(visitor)'s methods.

  @itemlist(
    @item{The words are those from @rhombus(start) up to
    @rhombus(end), which must be a valid range of
    @rhombus(bstr).},

    @item{The first word is at the @rhombus(address), and
    each subsequent one is 4 bytes further on (modulo
    2@superscript{64}).},

    @item{A partial word at the end of the range is left
    out, so that a caller can present the remaining bytes as
    data.})

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def code = #"\x1F\x20\x03\xD5\xC0\x03\x5F\xD6\x00\x00"
      decode_all(code, TextPrinter())
  )
}

@//=============================================================================
@section(~tag: "aarch64-coverage"){Coverage}

The decoder covers the whole of A64 as LLVM 23 knows it with
every feature enabled:
@itemlist(
  @item{the base instruction set and its many extensions,
  such as atomics, pointer authentication, memory tagging,
  and the memory copy and set instructions;},

  @item{scalar floating point;},

  @item{Advanced SIMD and the cryptographic instructions;},

  @item{SVE, through SVE2.2; and},

  @item{SME, through SME2.2.})

The words that are visited by
@rhombus(InstructionVisitor.instruction) are exactly those
that LLVM's disassembler accepts. It rejects some words that
the Arm architecture assigns a meaning, such as a memory
copy whose registers are not distinct, and so does this
library.

The decoder builds its tables of SVE and SME encodings the
first time that it decodes a word from either part of the
encoding space, which takes a few tens of milliseconds.
