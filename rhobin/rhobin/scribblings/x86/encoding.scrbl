#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/x86/decode open
      rhobin/x86/encoding open
      rhobin/x86/field open
      rhobin/x86/visitor open
      rhombus open)

@(def x86_eval = make_rhombus_eval())

@examples(
  ~eval: x86_eval
  ~hidden:
    import rhobin/x86 open
)

@title(~tag: "x86-encodings"){Encodings}

@docmodule(~open, rhobin/x86/encoding)

@doc(
  class Encoding()
){
  The details of an instruction's encoding that its operands
  do not capture, and that printing the exact encoding
  needs.

  Only the decoder makes these; there is no public
  constructor. An encoding also keeps the decoder's own
  description of the instruction's form, which is not part
  of this library's interface.

  The properties below describe the encoding. All offsets
  are in bytes from the start of the instruction. The
  examples use the following visitor:

  @examples(
    ~eval: x86_eval
    ~defn:
      class EncodingFinder():
        extends InstructionVisitor
        override method instruction(address, bytes, mnemonic, operands, encoding):
          encoding
    ~repl:
      def enc = decode(#"\x48\x8B\x44\x24\x08", EncodingFinder())
      [enc.prefix_end, enc.rex, enc.rex_used]
      [enc.map, enc.opcode, enc.modrm, enc.sib]
      [enc.disp_offset, enc.disp_size]
  )
}

@//=============================================================================
@section(~tag: "x86-encoding-sizes"){Mode and Sizes}

@doc(
  property (enc :: Encoding).mode :: Int
){
  The mode that the instruction was decoded in, as given to
  @rhombus(decode): @rhombus(64) or @rhombus(32).
}

@doc(
  property (enc :: Encoding).operand_size :: Int
){
  The instruction's operand size, in bits.
}

@doc(
  property (enc :: Encoding).address_size :: Int
){
  The instruction's address size, in bits.
}

@//=============================================================================
@section(~tag: "x86-encoding-prefixes"){Legacy and REX Prefixes}

@doc(
  property (enc :: Encoding).prefix_end :: Int
){
  The offset of the REX, VEX, or EVEX prefix that applies,
  if any. Otherwise, it is that of the opcode, or of the
  @tt{0F} byte that selects its map.

  The bytes before it are legacy prefixes, and REX prefixes
  that do not apply because other prefixes follow them.
}

@doc(
  property (enc :: Encoding).mandatory :: Int
){
  The prefix that selects the instruction (@rhombus(0x66),
  @rhombus(0xF2), or @rhombus(0xF3)), or @rhombus(0) if
  there is none. For VEX and EVEX, it is the prefix that the
  @tt{pp} field stands for.
}

@doc(
  property (enc :: Encoding).segment :: Int
){
  The segment-override prefix that applies, or @rhombus(0)
  if there is none.
}

@doc(
  property (enc :: Encoding).rex :: Int
){
  The REX prefix that applies, or @rhombus(0) if there is
  none.

  With a VEX or EVEX prefix, this has that prefix's W, R, X,
  and B bits (un-inverted) as the bits of a REX prefix,
  along with @rhombus(0x40).
}

@doc(
  property (enc :: Encoding).rex_used :: Int
){
  The bits of REX that affect the instruction, as a
  combination of @rhombus(8) for W, @rhombus(4) for R,
  @rhombus(2) for X, and @rhombus(1) for B.
}

@//=============================================================================
@section(~tag: "x86-encoding-opcode"){Opcode, ModRM, and SIB}

@doc(
  property (enc :: Encoding).opcode_offset :: Int
){
  The offset of the opcode byte.
}

@doc(
  property (enc :: Encoding).opcode :: Int
){
  The opcode byte, which follows the bytes that select its
  map, if any.
}

@doc(
  property (enc :: Encoding).map :: Int
){
  The opcode map. With a VEX or EVEX prefix, this is the
  number of the prefix's map.

  @table(
    [@elem{Number}, @elem{Map}],
    [@rhombus(0), @elem{the one-byte map}],
    [@rhombus(1), @tt{0F}],
    [@rhombus(2), @tt{0F38}],
    [@rhombus(3), @tt{0F3A}],
    [@rhombus(5), @elem{AVX512-FP16's map 5, only with EVEX}],
    [@rhombus(6), @elem{AVX512-FP16's map 6, only with EVEX}],
  )
}

@doc(
  property (enc :: Encoding).modrm :: Int
){
  The ModRM byte, or @rhombus(-1) if there is none.
}

@doc(
  property (enc :: Encoding).mod :: Int
){
  The @tt{mod} field of the ModRM byte, or @rhombus(-1) if
  there is none.
}

@doc(
  property (enc :: Encoding).sib :: Int
){
  The SIB byte, or @rhombus(-1) if there is none.
}

@//=============================================================================
@section(~tag: "x86-encoding-fields"){Displacement and Immediates}

The size of each of these is @rhombus(0) if the instruction
does not have it. The function @rhombus(fields) returns the
same information as a list.

@doc(
  property (enc :: Encoding).disp_offset :: Int
  property (enc :: Encoding).disp_size :: Int
){
  The offset and the size, in bytes, of the displacement, or
  of the memory offset of a @tt{movabs}.
}

@doc(
  property (enc :: Encoding).imm_offset :: Int
  property (enc :: Encoding).imm_size :: Int
){
  The offset and the size, in bytes, of the immediate, or of
  the offset of a relative branch.

  An @tt{is4} immediate does not count, since it names a
  register.
}

@doc(
  property (enc :: Encoding).imm2_offset :: Int
  property (enc :: Encoding).imm2_size :: Int
){
  The offset and the size, in bytes, of the second immediate
  of @tt{enter}, @tt{extrq}, or @tt{insertq}.
}

@//=============================================================================
@section(~tag: "x86-encoding-vex"){VEX and EVEX Prefixes}

@doc(
  enum VexKind
  | vex2
  | vex3
  | evex
){
  A kind of VEX prefix: two-byte (@tt{0xC5}), three-byte
  (@tt{0xC4}), or EVEX (@tt{0x62}).
}

@doc(
  property (enc :: Encoding).vex :: maybe(VexKind)
){
  The kind of VEX prefix that the instruction has, or
  @rhombus(#false) if it has none.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\xC5\xFC\x58\xC1", EncodingFinder()).vex
  )
}

@doc(
  property (enc :: Encoding).vvvv :: Int
){
  The prefix's @tt{vvvv} field (un-inverted, and with EVEX's
  @tt{V'} as its fifth bit), or @rhombus(0) without a
  prefix.
}

@doc(
  property (enc :: Encoding).vector_length :: Int
){
  The prefix's L field (@rhombus(0) or @rhombus(1)), or
  EVEX's @tt{L'L} (@rhombus(0) through @rhombus(2)). It is
  @rhombus(2) if @tt{L'L} is a rounding mode.
}

@doc(
  property (enc :: Encoding).evex :: Int
){
  The payload of an EVEX prefix, or @rhombus(0) if there is
  none. The payload is the three bytes after @tt{0x62}, as
  one number, with the first in the most significant byte.
}

@doc(
  property (enc :: Encoding).disp_scale :: Int
){
  The factor by which EVEX scales an 8-bit displacement (the
  N of ``disp8*N''), or @rhombus(1).
}

@//=============================================================================
@section(~tag: "x86-encoding-flags"){Flags}

@doc(
  enum EncodingFlag
  | operand_size_prefix
  | address_size_prefix
  | segment_override
  | low_byte_register
  | notrack
  | vector_length
  | ignored_bits
){
  A fact about an encoding that printing it exactly depends
  on:

  @table(
    [@elem{Flag}, @elem{Meaning}],
    [@rhombus(#'operand_size_prefix), @elem{@tt{0x66} sets the operand size}],
    [@rhombus(#'address_size_prefix), @elem{@tt{0x67} sets the size of an address that the instruction uses}],
    [@rhombus(#'segment_override), @elem{the segment override applies to a memory operand}],
    [@rhombus(#'low_byte_register), @elem{the instruction uses @tt{%spl}, @tt{%bpl}, @tt{%sil}, or @tt{%dil}, and so needs a REX prefix}],
    [@rhombus(#'notrack), @elem{@tt{0x3E} marks an indirect branch as @tt{notrack}}],
    [@rhombus(#'vector_length), @elem{VEX.L (or EVEX's @tt{L'L}) affects the instruction}],
    [@rhombus(#'ignored_bits), @elem{the encoding sets bits that the instruction ignores, and that LLVM's assembler would not set}],
  )

  An example of @rhombus(#'ignored_bits) is the low bits of
  an @tt{is4} immediate.
}

@doc(
  property (enc :: Encoding).flags :: List.of(EncodingFlag)
){
  The flags that hold for the encoding, in the order of the
  enumeration.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\x66\x8B\x44\x24\x08", EncodingFinder()).flags
  )
}
