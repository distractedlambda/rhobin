#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/x86/decode open
      rhobin/x86/encoding open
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
  property (enc :: Encoding).mode :: Int
  property (enc :: Encoding).prefix_end :: Int
  property (enc :: Encoding).rex :: Int
  property (enc :: Encoding).rex_used :: Int
  property (enc :: Encoding).opcode_offset :: Int
  property (enc :: Encoding).map :: Int
  property (enc :: Encoding).opcode :: Int
  property (enc :: Encoding).modrm :: Int
  property (enc :: Encoding).sib :: Int
  property (enc :: Encoding).disp_offset :: Int
  property (enc :: Encoding).disp_size :: Int
  property (enc :: Encoding).imm_offset :: Int
  property (enc :: Encoding).imm_size :: Int
  property (enc :: Encoding).imm2_offset :: Int
  property (enc :: Encoding).imm2_size :: Int
  property (enc :: Encoding).operand_size :: Int
  property (enc :: Encoding).address_size :: Int
  property (enc :: Encoding).mandatory :: Int
  property (enc :: Encoding).segment :: Int
  property (enc :: Encoding).vvvv :: Int
  property (enc :: Encoding).vector_length :: Int
  property (enc :: Encoding).evex :: Int
  property (enc :: Encoding).disp_scale :: Int
  property (enc :: Encoding).vex :: maybe(VexKind)
  property (enc :: Encoding).flags :: List.of(EncodingFlag)
  property (enc :: Encoding).mod :: Int
  enum VexKind
  | vex2
  | vex3
  | evex
  enum EncodingFlag
  | operand_size_prefix
  | address_size_prefix
  | segment_override
  | low_byte_register
  | notrack
  | vector_length
  | ignored_bits
){
  The details of an instruction's encoding that its operands
  do not capture, as the decoder found them, and as printing
  the exact encoding needs them. Only the decoder makes
  these (there is no public constructor); it packs the
  details into a few numbers, which the properties unpack,
  and it also keeps its own description of the instruction's
  form, which is not part of this library's interface. All
  offsets are in bytes from the start of the instruction.
  More specifically:
  @itemlist(
    @item{The @rhombus(mode) is @rhombus(64) or
    @rhombus(32), as given to @rhombus(decode).},

    @item{The @rhombus(prefix_end) is the offset of the REX,
    VEX, or EVEX prefix that applies, if any, and otherwise
    that of the opcode (or of the @tt{0F} byte that selects
    its map); the bytes before it are legacy prefixes (and
    REX prefixes that do not apply, because other prefixes
    follow them).},

    @item{The @rhombus(rex) is the REX prefix that applies,
    or @rhombus(0), and @rhombus(rex_used) has the bits of
    REX (W = 8, R = 4, X = 2, and B = 1) that affect the
    instruction. With a VEX or EVEX prefix, @rhombus(rex)
    holds the prefix's W, R, X, and B bits (un-inverted) as
    the bits of a REX prefix, along with @rhombus(0x40).},

    @item{The @rhombus(opcode_offset), @rhombus(map), and
    @rhombus(opcode) are the offset of the opcode byte, the
    opcode map (@rhombus(0) for the one-byte map, and
    @rhombus(1), @rhombus(2), and @rhombus(3) for @tt{0F},
    @tt{0F38}, and @tt{0F3A}, or with a VEX or EVEX prefix,
    the number of the prefix's map, which is the same for
    those three, and @rhombus(5) or @rhombus(6) for
    AVX512-FP16's maps), and the opcode byte itself.},

    @item{The @rhombus(modrm) and @rhombus(sib) are the
    ModRM and SIB bytes, or @rhombus(-1) for each that is
    absent; the @rhombus(Encoding.mod) property is the
    @tt{mod} field of the ModRM byte, or @rhombus(-1).},

    @item{The @rhombus(disp_offset) and @rhombus(disp_size)
    locate the displacement (or the memory offset of a
    @tt{movabs}), and the @rhombus(imm_offset) and
    @rhombus(imm_size) locate the immediate (or the offset
    of a relative branch), each with a size of @rhombus(0)
    if there is none; likewise, @rhombus(imm2_offset) and
    @rhombus(imm2_size) locate the second immediate of
    @tt{enter}, @tt{extrq}, and @tt{insertq}. (An @tt{is4}
    immediate, which names a register, does not count.)},

    @item{The @rhombus(operand_size) and
    @rhombus(address_size) are the instruction's operand and
    address sizes, in bits.},

    @item{The @rhombus(mandatory) is the prefix
    (@rhombus(0x66), @rhombus(0xF2), or @rhombus(0xF3)) that
    selects the instruction, or for VEX and EVEX, the prefix
    that the @tt{pp} field stands for, or @rhombus(0) if
    there is none; and the @rhombus(segment) is the
    segment-override prefix that applies, or @rhombus(0).},

    @item{The @rhombus(Encoding.vex) property is the kind of
    VEX prefix: @rhombus(#'vex2) for a two-byte VEX prefix
    (@tt{0xC5}), @rhombus(#'vex3) for a three-byte one
    (@tt{0xC4}), @rhombus(#'evex) for EVEX (@tt{0x62}), or
    @rhombus(#false) for none. The @rhombus(vvvv) is the
    prefix's @tt{vvvv} field (un-inverted, and with EVEX's
    @tt{V'} as its fifth bit), or @rhombus(0), and the
    @rhombus(vector_length) is its L field (@rhombus(0) or
    @rhombus(1)), or EVEX's @tt{L'L} (@rhombus(0) through
    @rhombus(2), or @rhombus(2) when it is a rounding
    mode).},

    @item{The @rhombus(evex) is the payload of an EVEX
    prefix (its three bytes after @tt{0x62}, as one number
    with the first in the most significant byte), or
    @rhombus(0), and the @rhombus(disp_scale) is the factor
    (the N of ``disp8*N'') by which EVEX scales an 8-bit
    displacement, or @rhombus(1).},

    @item{The @rhombus(Encoding.flags) property lists the
    facts about the encoding that printing it exactly
    depends on, in the order of the enumeration:
    @rhombus(#'operand_size_prefix) if @tt{0x66} sets the
    operand size; @rhombus(#'address_size_prefix) if
    @tt{0x67} sets the size of an address that the
    instruction uses; @rhombus(#'segment_override) if the
    segment override applies to a memory operand;
    @rhombus(#'low_byte_register) if the instruction uses
    @tt{%spl}, @tt{%bpl}, @tt{%sil}, or @tt{%dil} (and so
    needs a REX prefix); @rhombus(#'notrack) if @tt{0x3E}
    marks an indirect branch as @tt{notrack};
    @rhombus(#'vector_length) if VEX.L (or EVEX's @tt{L'L})
    affects the instruction; and @rhombus(#'ignored_bits) if
    the encoding sets bits that the instruction ignores, and
    that LLVM's assembler would not set (such as the low
    bits of an @tt{is4} immediate).})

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
      decode(#"\x66\x8B\x44\x24\x08", EncodingFinder()).flags
      decode(#"\xC5\xFC\x58\xC1", EncodingFinder()).vex
  )
}
