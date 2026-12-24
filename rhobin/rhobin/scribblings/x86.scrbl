#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhombus open
      rhobin/x86)

@(def x86_eval = make_rhombus_eval())

@examples(
  ~eval: x86_eval
  ~hidden:
    import rhobin/x86
)

@title(~tag: "x86"){x86 Instructions}

@docmodule(rhobin/x86)

The @rhombusmodname(rhobin/x86) library decodes and prints
x86 instructions, in 64-bit mode (x86-64) and in 32-bit
mode, representing each as an immutable
@rhombus(x86.Instruction, ~class). It knows nothing about
object files or symbols; it maps bytes to instructions, and
instructions to assembly text, and leaves it to its clients
(such as a disassembler of whole objects) to decide which
bytes to decode and what to call the addresses they refer
to.

An instruction passes through four representations on its
way to text:
@itemlist(
  @item{Bytes: between 1 and 15 of them, starting with any
  number of prefixes, then an opcode (perhaps in a VEX or
  EVEX prefix's opcode map), and then whatever ModRM, SIB,
  displacement, and immediate fields the opcode calls for.},

  @item{An @rhombus(x86.Instruction, ~class), which
  @rhombus(x86.decode) produces from bytes: the
  @italic{architectural} instruction, as a mnemonic (Intel's
  name for the instruction, without any of AT&T syntax's
  size suffixes) and a list of typed operands (registers,
  immediates, memory operands, branch targets as absolute
  addresses, and so on) in Intel's order, along with the
  bytes themselves, the address that they were decoded at,
  and an @rhombus(x86.Encoding, ~class), which records the
  details of the encoding that the operands do not (which
  prefixes apply, the kind of REX or VEX prefix, the sizes
  and offsets of the displacement and immediates, and so
  on).},

  @item{An @rhombus(x86.Notation, ~class), which
  @rhombus(x86.Instruction.notation) produces from an
  instruction: the prefixes, mnemonic, and operands to
  print, in AT&T or Intel syntax (as chosen by
  @rhombus(~syntax)), after choosing the mnemonic's suffix,
  the order of the operands, which prefixes to show, and (in
  the exact mode of @secref("x86-printing")) the hints that
  make an assembler reproduce the original bytes.},

  @item{Text, which @rhombus(x86.Notation.to_string)
  produces from a notation (and
  @rhombus(x86.Instruction.to_string) from an instruction),
  and whose spelling follows LLVM's, so that LLVM's
  assembler accepts it.})

@examples(
  ~eval: x86_eval
  ~repl:
    def insn = x86.decode(#"\x48\x8B\x44\x24\x08")
    insn.mnemonic
    insn.operands
    insn.size
    insn.notation()
    insn.to_string()
    insn.to_string(~syntax: #'intel)
)

The decoder covers the instructions that LLVM's disassembler
decodes in the same modes, with few exceptions. More
specifically:
@itemlist(
  @item{The legacy opcode maps (the one-byte map, and the
  @tt{0F}, @tt{0F38}, and @tt{0F3A} maps), with the
  general-purpose and system instructions, x87, MMX, SSE
  through SSE4.2 (and SSE4a), and extensions such as AES-NI,
  SHA, GFNI, CET, WAITPKG, ENQCMD, RAO-INT, UINTR, FRED,
  SEV-SNP, TDX, VIA's PadLock, and the like.},

  @item{The VEX maps, with AVX, AVX2, FMA, FMA4, F16C, BMI1
  and BMI2, AVX-VNNI (and its INT8 and INT16 variants),
  AVX-IFMA, AVX-NE-CONVERT, VAES, VPCLMULQDQ, GFNI, SM3,
  SM4, SHA512, CMPccXADD, and the VEX-encoded mask-register
  instructions of AVX-512.},

  @item{The EVEX maps (@tt{0F}, @tt{0F38}, and @tt{0F3A},
  plus AVX512-FP16's maps 5 and 6), with AVX-512 and its
  extensions: masking and zeroing, broadcasts, static
  rounding and suppression of exceptions, compressed 8-bit
  displacements, the vector registers 16 through 31, and
  gathers and scatters (and AVX512-ER, but not AVX512-PF).})

The tables of the opcode maps were checked against LLVM's
disassembler over every value of the fields that select an
instruction, and the decoder and printer against LLVM's
assembler and disassembler over random encodings and
compiler output; see @secref("x86-decoding") for the few
places where they deliberately differ.

There is no 16-bit mode (although 16-bit operand and address
sizes are decoded in the other two modes), and the following
are not decoded at all, but produce an
@rhombus(x86.Unknown, ~class) instead: APX (the REX2 prefix,
EVEX map 4, the extended general-purpose registers, and
EVEX-promoted instructions), AMX, XOP and TBM, 3DNow!
(except @tt{femms}), Key Locker, AVX512-PF (whose
instructions LLVM still decodes), @tt{vp2intersect},
AVX512-BMM, @tt{vpermil2ps} and @tt{vpermil2pd}, and far
branches with an immediate pointer (@tt{ljmp} and
@tt{lcall} with a selector and an offset, which exist only
outside 64-bit mode).

@local_table_of_contents()

@//=============================================================================
@section(~tag: "x86-decoding"){Decoding}

Decoding never fails on a nonempty range of bytes: bytes
that do not begin an instruction that this library knows
produce an @rhombus(x86.Unknown, ~class), which prints as a
@tt{.byte} directive, and which covers just the first byte
(so that decoding can resume at the next), except that an
instruction cut short by the end of the range produces an
@rhombus(x86.Unknown, ~class) that covers the rest of the
range. An instruction longer than 15 bytes (which can only
happen with redundant prefixes) is likewise invalid, and
produces an @rhombus(x86.Unknown, ~class) of one byte, as on
the processor.

Where LLVM's disassembler and the processor disagree about
an encoding that no compiler emits, the decoder mostly
follows LLVM, so that the encodings that it decodes are
essentially those that LLVM's disassembler accepts. The
choices that matter, including the few places where the
decoder deliberately differs from LLVM, are as follows:
@itemlist(
  @item{Of several segment-override prefixes, the last
  applies, as does the last of @tt{0xF2} and @tt{0xF3}; a
  REX prefix applies only immediately before the opcode (a
  legacy prefix after it voids it). Where @tt{0xF2},
  @tt{0xF3}, or @tt{0x66} selects no form of an
  instruction, or a form that is invalid with the
  instruction's ModRM byte, the form without the prefix is
  selected, and @tt{0x66} is then an operand-size prefix.
  Like LLVM, relative jumps and near returns in 64-bit mode
  take @tt{0x66} as an operand-size prefix (as on AMD's
  processors, but not Intel's), but near calls and indirect
  jumps ignore it (as on Intel's, but not AMD's).},

  @item{Like LLVM, the decoder accepts @tt{0x66}, @tt{0xF2},
  @tt{0xF3}, and REX prefixes before a VEX or EVEX prefix,
  ignoring @tt{0x66} and REX (and showing @tt{rep} or
  @tt{repne}), and it rejects a @tt{lock} prefix there (as
  an @rhombus(x86.Unknown, ~class) of one byte), and a VEX
  or EVEX prefix whose @tt{vvvv} (or @tt{V'}) field names a
  register that the instruction does not use. An EVEX
  @tt{L'L} of 3 is taken as 512 bits. Outside 64-bit mode,
  @tt{0xC4}, @tt{0xC5}, and @tt{0x62} begin VEX and EVEX
  prefixes only if the next byte is at least @tt{0xC0}
  (which @tt{les}, @tt{lds}, and @tt{bound} cannot have),
  and the top bit of @tt{vvvv} is ignored, but still must be
  clear if the instruction does not use @tt{vvvv}.},

  @item{Unlike LLVM, the decoder takes the register of an
  @tt{is4} immediate (as of FMA4 and @tt{vblendvps}) from
  only three bits outside 64-bit mode, where LLVM shows the
  nonexistent @tt{xmm8} through @tt{xmm15}; it rejects a
  VEX or EVEX form whose W bit selects a 64-bit
  general-purpose register outside 64-bit mode (except where
  LLVM ignores W in a VEX form, or in a @tt{vmovd}); and it
  decodes CMPccXADD, the @tt{fsgsbase} instructions,
  @tt{prefetchit0} and @tt{prefetchit1}, MOVRS, and
  @tt{urdmsr} and @tt{uwrmsr} only in 64-bit mode.},

  @item{A SIB byte without an index produces a
  @rhombus(x86.Memory, ~class) whose index is @tt{%riz} (or
  @tt{%eiz}) where the other fields would not otherwise
  imply the SIB byte, as LLVM shows it, and the @tt{%ds}
  segment of a string instruction's source is left out, as
  LLVM's assembler leaves it out.},

  @item{A 16-bit absolute address (outside 64-bit mode, with
  @tt{0x67}) is zero-extended, as on the processor, and does
  not show the prefix, whereas LLVM sign-extends the address
  and shows an @tt{addr16} that its assembler takes for part
  of a different instruction.})

@doc(
  fun x86.decode(
    bstr :: Bytes,
    ~start: start :: Nat = 0,
    ~end: end :: maybe(Nat) = #false,
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~mode: mode :: Any.of(64, 32) = 64,
  ) :: x86.Instruction
){
  Decodes the instruction that starts at @rhombus(start) in
  @rhombus(bstr), reading no further than @rhombus(end)
  (which defaults to the length of @rhombus(bstr)), in
  64-bit or 32-bit @rhombus(mode), as if it were at
  @rhombus(address), which is what the instruction's
  relative branch target (if any) is relative to. The
  decoder computes targets modulo 2@superscript{64} in
  64-bit mode, and modulo 2@superscript{32} in 32-bit mode;
  the target of @tt{EB FC} (a two-byte @tt{jmp} back by 4
  bytes) at address @rhombus(0), for instance, is
  @rhombus(0xFFFFFFFFFFFFFFFE) in 64-bit mode and
  @rhombus(0xFFFFFFFE) in 32-bit mode.

  The result is an @rhombus(x86.Unknown, ~class) if the
  bytes do not begin an instruction that this library knows,
  as described above. It is an error for the range from
  @rhombus(start) to @rhombus(end) to be empty, for
  @rhombus(end) to exceed the length of @rhombus(bstr), or
  for @rhombus(address) to exceed 2@superscript{32} - 1 in
  32-bit mode.

  @examples(
    ~eval: x86_eval
    ~repl:
      x86.decode(#"\xC3").to_string()
      def jmp = x86.decode(#"\xEB\xFE", ~address: 0x1000)
      jmp.operands
      jmp.to_string()
      x86.decode(#"\x40", ~mode: 32).to_string()
      x86.decode(#"\x40")
      x86.decode(#"\xE8\x00\x00").size
      x86.decode(#"\x0F\x04\x90").size
      x86.decode(Bytes.make(15, 0x66) ++ #"\x90").size
  )
}

@doc(
  fun x86.decode_all(
    bstr :: Bytes,
    ~start: start :: Nat = 0,
    ~end: end :: maybe(Nat) = #false,
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~mode: mode :: Any.of(64, 32) = 64,
  ) :: List.of(x86.Instruction)
){
  Decodes the instructions of @rhombus(bstr) from
  @rhombus(start) up to @rhombus(end) (which defaults to the
  length of @rhombus(bstr)), one after another, as by
  @rhombus(x86.decode), where the first instruction is at
  @rhombus(address) and each subsequent one follows the one
  before it (with addresses that wrap around to @rhombus(0)
  after 2@superscript{64} - 1, or after 2@superscript{32} -
  1 in 32-bit mode). The instructions cover the range
  exactly, since bytes that do not decode become
  @rhombus(x86.Unknown, ~class)s; an empty range produces an
  empty list.

  It is an error for @rhombus(start) to exceed
  @rhombus(end), for @rhombus(end) to exceed the length of
  @rhombus(bstr), or for @rhombus(address) to exceed
  2@superscript{32} - 1 in 32-bit mode.

  @examples(
    ~eval: x86_eval
    ~repl:
      def code = #"\x55\x48\x89\xE5\x5D\xC3\x0F"
      for List (insn in x86.decode_all(code, ~address: 0x400)):
        [insn.address, insn.to_string()]
  )
}

@doc(
  class x86.Instruction(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    bytes :: ImmutableBytes,
    mnemonic :: Symbol,
    operands :: List.of(x86.Operand),
    encoding :: maybe(x86.Encoding),
  ):
    nonfinal
  property (insn :: x86.Instruction).size :: Nat
  property (insn :: x86.Instruction).rip_target :: maybe(Nat)
){
  A decoded instruction at @rhombus(address), which
  @rhombus(bytes) encode.

  The @rhombus(mnemonic) is the instruction's mnemonic as a
  symbol, as LLVM's Intel syntax spells it (such as
  @rhombus(#'mov), @rhombus(#'vfmadd213sd), or
  @rhombus(#'fucompi)), which never includes an AT&T size
  suffix; nor does it reflect the predicate aliases of
  @secref("x86-printing"), so a @tt{cmpeqps} has the
  mnemonic @rhombus(#'cmpps). An
  @rhombus(x86.Unknown, ~class) has the mnemonic
  @rhombus(#'unknown). Since many encodings share a mnemonic
  (and the same mnemonic can even name unrelated
  instructions, as @tt{movsd} does), the types and sizes of
  the operands distinguish them.

  The @rhombus(operands) are @rhombus(x86.Operand, ~annot)s,
  in Intel's order (that is, with the destination first),
  including the implicit ones that LLVM shows (such as the
  @tt{%st(0)} of an x87 instruction, or the memory operands
  of a string instruction). An implicit shift count of 1 is
  an @rhombus(x86.Immediate, ~class) of size @rhombus(0),
  which is not printed.

  The @rhombus(encoding) describes the encoding, as an
  @rhombus(x86.Encoding, ~class), or is @rhombus(#false) for
  an @rhombus(x86.Unknown, ~class). Printing relies on it
  (for an instruction's suffix and prefixes, and for exact
  printing), as do @rhombus(x86.Instruction.fields) and
  @rhombus(x86.Instruction.symbolize).

  The @rhombus(x86.Instruction.size) property is the number
  of @rhombus(bytes), and the
  @rhombus(x86.Instruction.rip_target) property is the
  absolute address that the instruction's RIP-relative
  memory operand refers to (i.e., the address of the end of
  the instruction plus the displacement, modulo
  2@superscript{64}), or @rhombus(#false) if it has none, or
  if the displacement is an
  @rhombus(x86.Symbolic, ~class). A memory operand relative
  to @tt{%eip} (with an address-size prefix in 64-bit mode)
  counts as well, with the address modulo
  2@superscript{32}, as the processor computes it.

  An instruction can be constructed directly, but nothing
  then checks that its @rhombus(mnemonic),
  @rhombus(operands), and @rhombus(encoding) correspond to
  its @rhombus(bytes); in particular, printing it may
  produce text that does not assemble to the
  @rhombus(bytes), or that does not assemble at all. (An
  instruction prints, as a value, with its address and its
  text, such as @tt{#<x86.Instruction 0x0: nop>}.)

  @examples(
    ~eval: x86_eval
    ~repl:
      def load = x86.decode(#"\x48\x8B\x05\x10\x00\x00\x00", ~address: 0x1000)
      load.to_string()
      load.rip_target
  )
}

@doc(
  class x86.Unknown():
    extends x86.Instruction
    constructor (
      address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
      bytes :: ImmutableBytes,
    )
){
  Bytes at @rhombus(address) that do not decode as an
  instruction: an undefined or unsupported opcode, an
  instruction that is invalid as encoded, or an instruction
  cut short by the end of the bytes. Its
  @rhombus(x86.Instruction.mnemonic) is
  @rhombus(#'unknown), it has no operands, and its
  @rhombus(x86.Instruction.encoding) is @rhombus(#false);
  its text is always a @tt{.byte} directive with the
  @rhombus(bytes), which reassembles to exactly the
  @rhombus(bytes).
}

@doc(
  class x86.Encoding()
  property (enc :: x86.Encoding).mode :: Int
  property (enc :: x86.Encoding).prefix_end :: Int
  property (enc :: x86.Encoding).rex :: Int
  property (enc :: x86.Encoding).rex_used :: Int
  property (enc :: x86.Encoding).opcode_offset :: Int
  property (enc :: x86.Encoding).map :: Int
  property (enc :: x86.Encoding).opcode :: Int
  property (enc :: x86.Encoding).modrm :: Int
  property (enc :: x86.Encoding).sib :: Int
  property (enc :: x86.Encoding).disp_offset :: Int
  property (enc :: x86.Encoding).disp_size :: Int
  property (enc :: x86.Encoding).imm_offset :: Int
  property (enc :: x86.Encoding).imm_size :: Int
  property (enc :: x86.Encoding).imm2_offset :: Int
  property (enc :: x86.Encoding).imm2_size :: Int
  property (enc :: x86.Encoding).operand_size :: Int
  property (enc :: x86.Encoding).address_size :: Int
  property (enc :: x86.Encoding).mandatory :: Int
  property (enc :: x86.Encoding).segment :: Int
  property (enc :: x86.Encoding).vvvv :: Int
  property (enc :: x86.Encoding).vector_length :: Int
  property (enc :: x86.Encoding).evex :: Int
  property (enc :: x86.Encoding).disp_scale :: Int
  property (enc :: x86.Encoding).vex :: maybe(x86.VexKind)
  property (enc :: x86.Encoding).flags :: List.of(x86.EncodingFlag)
  property (enc :: x86.Encoding).mod :: Int
  enum x86.VexKind
  | vex2
  | vex3
  | evex
  enum x86.EncodingFlag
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
  and it also keeps its own description of the
  instruction's form, which is not part of this library's
  interface. All offsets are in bytes from the start of the
  instruction. More specifically:
  @itemlist(
    @item{The @rhombus(mode) is @rhombus(64) or
    @rhombus(32), as given to @rhombus(x86.decode).},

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
    absent; the @rhombus(x86.Encoding.mod) property is the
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

    @item{The @rhombus(x86.Encoding.vex) property is the
    kind of VEX prefix: @rhombus(#'vex2) for a two-byte VEX
    prefix (@tt{0xC5}), @rhombus(#'vex3) for a three-byte one
    (@tt{0xC4}), @rhombus(#'evex) for EVEX (@tt{0x62}), or
    @rhombus(#false) for none. The @rhombus(vvvv) is the
    prefix's @tt{vvvv} field (un-inverted, and with EVEX's
    @tt{V'} as its fifth bit), or @rhombus(0), and the
    @rhombus(vector_length) is its L field (@rhombus(0) or
    @rhombus(1)), or EVEX's @tt{L'L} (@rhombus(0) through
    @rhombus(2), or @rhombus(2) when it is a rounding mode).},

    @item{The @rhombus(evex) is the payload of an EVEX
    prefix (its three bytes after @tt{0x62}, as one number
    with the first in the most significant byte), or
    @rhombus(0), and the @rhombus(disp_scale) is the factor
    (the N of ``disp8*N'') by which EVEX scales an 8-bit
    displacement, or @rhombus(1).},

    @item{The @rhombus(x86.Encoding.flags) property lists
    the facts about the encoding that printing it exactly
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
    ~repl:
      def enc = x86.decode(#"\x48\x8B\x44\x24\x08").encoding
      [enc.prefix_end, enc.rex, enc.rex_used]
      [enc.map, enc.opcode, enc.modrm, enc.sib]
      [enc.disp_offset, enc.disp_size]
      x86.decode(#"\x66\x8B\x44\x24\x08").encoding.flags
      x86.decode(#"\xC5\xFC\x58\xC1").encoding.vex
  )
}

@//=============================================================================
@section(~tag: "x86-printing"){Printing}

Text follows LLVM's syntax, as @tt{llvm-objdump -d} and
@tt{llvm-mc --disassemble} print it (with or without
@tt{-M intel}), so that LLVM's assembler (@tt{llvm-mc})
accepts it. In AT&T syntax (the default), the operands are
in reverse order, registers have a @tt{%} and immediates a
@tt{$}, and the mnemonic has the size suffix that LLVM gives
it (as in @tt{movl}, @tt{callq}, or @tt{vcvtpd2psx}); in
Intel syntax, the text is in LLVM's dialect of Intel
syntax, which LLVM's assembler accepts after
@tt{.intel_syntax noprefix} (with memory sizes such as
@tt{dword ptr}, and a symbolic immediate as @tt{offset
sym}). Numbers are in hexadecimal, and a relative branch
target is the absolute address that it refers to, as
@tt{llvm-objdump} prints it.

@examples(
  ~eval: x86_eval
  ~repl:
    def vadd = x86.decode(#"\x62\xF1\x7C\x99\x58\xC1")
    vadd.to_string()
    vadd.to_string(~syntax: #'intel)
    def movs = x86.decode(#"\xF3\x48\xA5")
    movs.to_string()
    movs.to_string(~syntax: #'intel)
)

Matching LLVM's text exactly is not a goal, however; the
text differs from LLVM's where LLVM's own text would not
assemble to an equivalent instruction. In Intel syntax, for
instance, where nothing would show that an instruction's
operand size is 16 bits (as for @tt{ret} with @tt{0x66}, or
a @tt{push} of a segment register), the text has a separate
@tt{data16} prefix and the 32-bit form; @tt{pushf} and
@tt{popf} with @tt{0x66} are @tt{pushfw} and @tt{popfw}; a
32-bit far @tt{jmp} through memory is @tt{jmp fword ptr}
(where LLVM's @tt{jmp} would assemble as a near jump). In
either syntax, an EVEX zeroing without a mask (which does
nothing, and which LLVM prints as @tt{{%k0} {z}}, which it
cannot assemble) is not shown at all.

An instruction prints in one of two modes, as selected by
the @rhombus(~exact) argument of
@rhombus(x86.Instruction.notation) and
@rhombus(x86.Instruction.to_string):
@itemlist(
  @item{In the @deftech{natural} mode (the default), the
  text is the readable form of the instruction, with only
  those prefixes that may matter (@tt{lock}, @tt{notrack},
  @tt{rep} and @tt{repne} where they are not part of the
  opcode, or are the @tt{xrelease} and @tt{xacquire} hints
  of an instruction with @tt{lock}, and an address-size
  prefix that the instruction does not use, as @tt{addr32}),
  and with LLVM's @tt{{vex}} or @tt{{evex}} where LLVM
  prints them, to tell a VEX and an EVEX instruction with
  the same mnemonic and operands apart (as for AVX-VNNI).
  LLVM's assembler turns it into an equivalent instruction
  (the same mnemonic and operands), but not necessarily the
  same bytes; prefixes that do nothing (such as a segment
  override on a branch, or a REX prefix with no effect) are
  left out, for instance, and an assembler picks the
  shortest form of an instruction that has several.},

  @item{In the @deftech{exact} mode, the text is such that
  LLVM's assembler turns it into exactly the original
  bytes, if possible. Starting from the @tech{natural}
  text, the printer adds whatever LLVM needs in order to
  pick the original encoding, and falls back to a
  @tt{.byte} directive (with the instruction's bytes) when
  nothing would. In AT&T and Intel syntax alike, the
  additions are:
  @itemlist(
    @item{LLVM's pseudo-prefixes: @tt{{disp8}} for an 8-bit
    displacement of zero (which LLVM would leave out),
    @tt{{disp32}} for a 32-bit displacement that would fit
    in 8 bits (with EVEX, after scaling) and for a branch
    with a 32-bit offset that would fit in 8 bits,
    @tt{{vex3}} for a three-byte VEX prefix where LLVM would
    use a two-byte one (or swap the operands of a
    commutative instruction to make that possible),
    @tt{{evex}} for every EVEX instruction (since LLVM would
    use VEX where it can), and @tt{{rex}} for a REX prefix
    with no bits set (@tt{0x40}) that the instruction does
    not need;},

    @item{the @tt{.s} suffix (as in @tt{movl.s}) of a
    register-to-register form whose operands are encoded in
    the reverse of the direction that LLVM picks by default;
    and},

    @item{separate prefix statements before the
    instruction, for prefixes that the instruction does not
    imply, or that it does not have in the order in which
    LLVM's assembler would emit them: the segment names
    (@tt{cs}, @tt{ds}, and so on), @tt{data16}, @tt{addr32}
    (or @tt{addr16} in 32-bit mode), @tt{lock;}, @tt{rep;},
    @tt{repne;}, @tt{rex64}, and @tt{.byte} for other REX
    prefixes (as in @tt{.byte 0x44;}). Where it helps, an
    operand-size prefix is also printed separately, with the
    instruction printed at its default operand size, as for
    the multi-byte @tt{nop}s that LLVM emits as padding but
    cannot assemble as instructions.})})

@examples(
  ~eval: x86_eval
  ~defn:
    fun both(bstr :: Bytes):
      def insn = x86.decode(bstr)
      [insn.to_string(), insn.to_string(~exact: #true)]
  ~repl:
    both(#"\x8B\x40\x00")
    both(#"\x8B\x80\x10\x00\x00\x00")
    both(#"\x8B\xC1")
    both(#"\x40\x90")
    both(#"\xC4\xE1\x79\x58\xC1")
    both(#"\x26\xF3\x90")
    both(#"\x66\x66\x2E\x0F\x1F\x84\x00\x00\x00\x00\x00")
    both(#"\x81\xC0\x10\x00\x00\x00")
)

An encoding prints as @tt{.byte} in the @tech{exact} mode
when LLVM's assembler cannot be made to produce it; that is,
when no text leads LLVM to choose it among the encodings of
the same instruction. The cases are numerous but rare (none
occur in the compiler output that this library is tested
against), and they include: a form whose immediate is 16 or
32 bits wide but whose value would fit in a sign-extended
8-bit immediate (as in the last example above), a form that
has a shorter alternative with the accumulator, @tt{int $3}
(rather than @tt{int3}), a shift by an immediate 1, the
forms of @tt{xchg} that have a one-byte alternative, the
reversed register-to-register forms that @tt{.s} cannot
select, the aliases of opcodes that LLVM never emits (such
as @tt{0x82} in 32-bit mode, and the two-byte @tt{inc} and
@tt{dec} of a register there), a REX prefix that sets bits
which the instruction ignores along with bits that it uses
(or along with prefixes that the instruction implies), a VEX
or EVEX prefix with W, R, X, B, or L set where they have no
effect, or with other ignored bits set, EVEX's @tt{L'L} with
@tt{{sae}}, an EVEX zeroing without a mask, 16-bit relative
branches, several uses of 16-bit addressing (for which LLVM
ignores @tt{{disp8}} and @tt{{disp32}}), and in Intel
syntax, a few instructions whose operand size Intel syntax
cannot express (such as @tt{push} of a 16-bit immediate, and
the @tt{push} and @tt{pop} of @tt{fs} and @tt{gs} in 64-bit
mode). An @rhombus(x86.Unknown, ~class) always prints as
@tt{.byte}.

There is one caveat, which applies in both modes: a
relative branch target prints as the absolute address that
it refers to, and LLVM's assembler reads such a number as
an absolute address, which it cannot resolve in an object
file, so it assembles the branch in its 4-byte form with a
relocation against that address. A client that wants text
that reassembles to the original bytes should therefore
replace targets with labels or with expressions relative to
a label (such as @tt{.L1+5}), using
@rhombus(x86.Instruction.symbolize); see
@secref("x86-symbolization").

@doc(
  method (insn :: x86.Instruction).notation(
    ~syntax: style :: Any.of(#'att, #'intel) = #'att,
    ~aliases: aliases :: Boolean = #true,
    ~exact: exact :: Boolean = #false,
  ) :: x86.Notation
){
  Produces the notation to print for @rhombus(insn), in AT&T
  syntax (if @rhombus(style) is @rhombus(#'att)) or Intel
  syntax (if it is @rhombus(#'intel)), and in the
  @tech{exact} mode if @rhombus(exact) is true, and in the
  @tech{natural} mode otherwise.

  If @rhombus(aliases) is true, the predicate aliases of the
  SSE and AVX comparisons apply: a @tt{cmpps},
  @tt{cmppd}, @tt{cmpss}, or @tt{cmpsd} with a predicate
  below 8, or a @tt{vcmpps}, @tt{vcmppd}, @tt{vcmpss}, or
  @tt{vcmpsd} with a predicate below 32, prints with the
  predicate in its mnemonic instead of as an immediate (as
  in @tt{cmpltps} for @tt{cmpps} with @tt{$0x1}), as LLVM
  prints it. Since LLVM's assembler does not recognize these
  aliases after a @tt{lock}, @tt{notrack}, @tt{rep}, or
  @tt{repne} prefix, they do not apply to an instruction
  with one, either. These are the only aliases; x86 text
  otherwise has one mnemonic for each instruction, and
  @rhombus(aliases) changes nothing else.

  @examples(
    ~eval: x86_eval
    ~repl:
      def cmp = x86.decode(#"\x0F\xC2\xC1\x01")
      cmp.notation()
      cmp.notation(~aliases: #false)
      cmp.notation(~syntax: #'intel)
      cmp.notation(~syntax: #'intel, ~aliases: #false)
  )
}

@doc(
  method (insn :: x86.Instruction).to_string(
    ~syntax: style :: Any.of(#'att, #'intel) = #'att,
    ~aliases: aliases :: Boolean = #true,
    ~exact: exact :: Boolean = #false,
    ~separator: separator :: String = " ",
  ) :: String
){
  Equivalent to:
  @rhombusblock(
    insn.notation(~syntax: style, ~aliases: aliases, ~exact: exact)
      .to_string(~separator: separator)
  )
}

@doc(
  class x86.Notation(
    ~style: style :: Any.of(#'att, #'intel) = #'att,
    ~prefixes: prefixes :: List.of(String) = [],
    ~mnemonic: mnemonic :: String,
    ~operands: operands :: List = [],
  )
  method (notation :: x86.Notation).to_string(
    ~separator: separator :: String = " ",
  ) :: String
){
  The notation of an instruction, in AT&T or Intel syntax
  (as given by @rhombus(style)): the @rhombus(prefixes) to
  print before the mnemonic, the @rhombus(mnemonic) itself
  (such as @rhombus("movl"), @rhombus("mov"), or
  @rhombus(".byte")), and the @rhombus(operands) to print
  after it, in the order in which they are printed.

  The @rhombus(prefixes) are prefix mnemonics (such as
  @rhombus("lock") and @rhombus("rep")), separate prefix
  statements (such as @rhombus("data16"),
  @rhombus("rex64"), @rhombus("lock;"), or
  @rhombus(".byte 0x44;")), and LLVM's pseudo-prefixes (such
  as @rhombus("{disp32}")), as described in
  @secref("x86-printing"). The @rhombus(operands) are
  @rhombus(x86.Operand, ~annot)s, except that an
  @rhombus(x86.Indirect, ~class) marks the operand of an
  indirect branch, an @rhombus(x86.Literal, ~class) stands
  for text that has no operand of its own (such as the
  @tt{%st} that LLVM shows for the implicit top of the x87
  stack), and plain integers are the bytes of a @tt{.byte}
  directive.

  The @rhombus(x86.Notation.to_string) method produces the
  text of the notation: the @rhombus(prefixes), each
  followed by a space; then the @rhombus(mnemonic); and
  then the @rhombus(separator) and the text of the
  @rhombus(operands), separated by commas, if there are any.
  With a tab as the @rhombus(separator), this is the layout
  of @tt{llvm-objdump}.

  @examples(
    ~eval: x86_eval
    ~repl:
      def notation = x86.decode(#"\xF0\x48\x0F\xC1\x07").notation()
      notation.prefixes
      notation.mnemonic
      notation.operands
      notation.to_string()
      notation.to_string(~separator: "\t")
  )
}

@doc(
  class x86.Indirect(operand :: x86.Operand)
){
  The @rhombus(operand) of an indirect branch in a notation,
  which AT&T syntax marks with a @tt{*} (as in
  @tt{callq *%rax} or @tt{jmpq *0x8(%rax)}), and which Intel
  syntax prints as it is.
}

@doc(
  class x86.Literal(text :: String)
){
  An operand of a notation that prints as the
  @rhombus(text) itself, in either syntax. The printer uses
  it for the @tt{%st} (or @tt{st}, in Intel syntax) that
  LLVM shows for the implicit top of the x87 stack, in place
  of the register @tt{%st(0)}, which the instruction's
  @rhombus(x86.Instruction.operands) have.

  @examples(
    ~eval: x86_eval
    ~repl:
      x86.decode(#"\xDB\xE9").notation().operands
  )
}

@//=============================================================================
@section(~tag: "x86-symbolization"){Symbolization}

A disassembler that knows an object's symbols and
relocations can present the values that refer to them
symbolically, by replacing an instruction's
@deftech{fields} (the parts of its encoding that a
relocation can modify) with @rhombus(x86.Symbolic, ~class)
expressions. An instruction has up to three fields, as
@rhombus(x86.Instruction.fields) reports them: a
displacement (or the memory offset of a @tt{movabs}), an
immediate (or the offset of a relative branch), and the
second immediate of @tt{enter}, @tt{extrq}, and
@tt{insertq}. A client maps a relocation at offset
@italic{k} in an instruction to the field at offset
@italic{k}, if there is one, and replaces the field with
@rhombus(x86.Instruction.symbolize).

The text of an @rhombus(x86.Symbolic, ~class) is printed
verbatim, so it must be whatever LLVM's assembler expects
in that position, including any relocation specifier (such
as @tt{@"@"PLT}, @tt{@"@"GOTPCREL}, or @tt{@"@"TPOFF}).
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
@tt{R_X86_64_PLT32} with the addend @rhombus(-4) in the
last four bytes of a @tt{call} becomes just
@tt{foo@"@"PLT}, while an @tt{R_X86_64_PC32} in the
displacement of an instruction that ends with a 4-byte
immediate needs the addend @rhombus(-8) to become just
@tt{foo}. An expression for an absolute field takes the
relocation's addend as it is.

@examples(
  ~eval: x86_eval
  ~repl:
    def call = x86.decode(#"\xE8\x00\x00\x00\x00")
    call.fields()
    call.symbolize(#'relative, x86.Symbolic("foo@PLT")).to_string()
    def load = x86.decode(#"\x48\x8B\x05\x00\x00\x00\x00")
    def got = load.symbolize(3, x86.Symbolic("foo@GOTPCREL"))
    got.to_string()
    got.to_string(~syntax: #'intel)
    def mov = x86.decode(#"\xB8\x00\x00\x00\x00")
    mov.symbolize(#'immediate, x86.Symbolic("sym")).to_string(~syntax: #'intel)
)

The width of a field is not part of the text, so an
assembler chooses it for a symbolic expression by its own
rules, which do not always agree with the original
encoding. LLVM's assembler makes a symbolic displacement 4
bytes wide, ignoring @tt{{disp8}} (and with EVEX, it does
not scale one); it encodes an arithmetic instruction with
the accumulator and a symbolic immediate in the general form
(@tt{0x81}) rather than in the short one (@tt{0x05} for
@tt{addl}, and so on); and it picks the 1-byte form of an
instruction that also has a 4-byte one (such as @tt{pushq},
@tt{imull}, the @tt{0x83} forms of @tt{addl} and the like,
and @tt{jmp} and the conditional jumps) only for an
expression that it can resolve itself, and that fits (such
as a label in range of a branch), but widens the field for
an expression that it leaves to a relocation (such as an
undefined symbol). Where the original field is 1 byte wide,
on the other hand, and the instruction has no other form
(as for @tt{movb $sym, %al}, @tt{int}, a shift count, or
@tt{loop}), the assembler keeps it 1 byte wide, with a
1-byte relocation.

So that the @tech{exact} text of a symbolized instruction
still reproduces the original bytes (with a relocation in
place of the field), @rhombus(x86.Instruction.symbolize)
refuses (producing @rhombus(#false)) to put an expression
where LLVM's assembler would not keep the field: in a
1-byte displacement, in the immediate of the short form of
an arithmetic instruction with the accumulator, and, for an
expression that is @rhombus(~relocated), in a 1-byte field
that has a wider form. A client that gets @rhombus(#false)
can keep the field numeric, and express its relocation some
other way (such as with a @tt{.reloc} directive).

@examples(
  ~eval: x86_eval
  ~repl:
    def push = x86.decode(#"\x6A\x05")
    push.fields()
    push.symbolize(#'immediate, x86.Symbolic("sym"), ~relocated: #true)
    push.symbolize(#'immediate, x86.Symbolic("k")).to_string(~exact: #true)
    def add = x86.decode(#"\x81\xC0\x00\x00\x00\x00")
    add.to_string(~exact: #true)
    add.symbolize(#'immediate, x86.Symbolic("sym")).to_string(~exact: #true)
)

@margin_note{LLVM's assembler also encodes a @tt{push} of
a symbolic immediate in Intel syntax outside 64-bit mode
with a 16-bit operand size (as @tt{pushw}), and no Intel
text leads it to the 32-bit form; so such an instruction
prints as @tt{.byte} in the @tech{exact} mode, and its
@tech{natural} text reassembles to a different
instruction.}

@doc(
  method (insn :: x86.Instruction).fields() :: List.of(x86.Field)
){
  Produces the @tech{fields} of @rhombus(insn), in order of
  offset (a displacement, then an immediate, then a second
  immediate), or @rhombus([]) for an
  @rhombus(x86.Unknown, ~class). The immediate of an
  instruction with a relative branch target is the
  @rhombus(#'relative) field; any other immediate is an
  @rhombus(#'immediate) field, whether it is a value or a
  shift count, except for an @tt{is4} immediate, which
  names a register, and so is not a field at all.
}

@doc(
  class x86.Field(kind :: x86.FieldKind, offset :: Nat, size :: Nat)
  enum x86.FieldKind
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
  method (insn :: x86.Instruction).symbolize(
    which :: x86.FieldKind || Nat,
    sym :: x86.Symbolic,
    ~relocated: relocated :: Any.to_boolean = #false,
  ) :: maybe(x86.Instruction)
){
  Produces an instruction like @rhombus(insn), but with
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
  @rhombus(x86.Immediate, ~class) operand, an
  @rhombus(#'immediate2) the second, and a
  @rhombus(#'relative) the @rhombus(x86.Relative, ~class)
  target. The result keeps the
  @rhombus(x86.Instruction.bytes) and
  @rhombus(x86.Instruction.encoding) of @rhombus(insn), and
  further fields can be symbolized in turn.

  It is an error for @rhombus(insn) to have no field that
  @rhombus(which) selects.

  Printing treats a symbolic value as unknown; that is, no
  choice that depends on a value (such as a predicate alias,
  or the shorter form that a small number would make LLVM's
  assembler choose) is made for one that an
  @rhombus(x86.Symbolic, ~class) stands for. In the
  @tech{exact} mode, the text of the result includes
  @rhombus(sym) unless the result prints as @tt{.byte}
  (which it does only where @rhombus(insn) does, apart from
  the Intel-syntax @tt{push} noted above); since a symbolic
  value rules out the alternatives that depend on a number,
  a symbolized instruction can even print exactly where
  @rhombus(insn) cannot (as can an @tt{addl} of a small
  number in the @tt{0x81} form).

  @examples(
    ~eval: x86_eval
    ~repl:
      def store = x86.decode(#"\xC7\x80\x00\x01\x00\x00\x78\x56\x34\x12")
      store.fields()
      store.symbolize(6, x86.Symbolic("sym")).to_string()
      store.symbolize(#'displacement, x86.Symbolic("tab")).to_string()
      x86.decode(#"\x8B\x40\x08").symbolize(#'displacement, x86.Symbolic("tab"))
  )
}

@doc(
  class x86.Symbolic(text :: String)
){
  An expression in place of a number (an immediate, a
  displacement, or a branch target), which prints as the
  @rhombus(text) itself, such as @rhombus("foo"),
  @rhombus("foo@PLT"), or @rhombus(".L1+8"), except that a
  symbolic immediate has a @tt{$} in front in AT&T syntax
  and an @tt{offset} in front in Intel syntax (so that it is
  not taken for a memory operand). A symbolic displacement
  of a RIP-relative memory operand prints as
  @tt{foo(%rip)} or @tt{[rip + foo]}.
}

@//=============================================================================
@section(~tag: "x86-operands"){Operands}

The operands of instructions are represented by the classes
of this section, which @rhombus(x86.Operand, ~annot) brings
together. Every operand is immutable and compares
structurally with @rhombus(==), and an operand records only
what its text conveys, along with the sizes that the text
may leave implicit, but not how an instruction encodes it;
the same @rhombus(x86.Register, ~class), for instance, can
come from any of an instruction's register fields, and the
same @rhombus(x86.Memory, ~class) from a ModRM byte with or
without a SIB byte.

@doc(
  annot.macro 'x86.Operand'
){
  Matches an operand of an instruction: an
  @rhombus(x86.Register, ~class), an
  @rhombus(x86.Immediate, ~class), an
  @rhombus(x86.Memory, ~class), an
  @rhombus(x86.Masked, ~class), an
  @rhombus(x86.Rounding, ~class), or an
  @rhombus(x86.Relative, ~class).
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-registers"){Registers}

@doc(
  class x86.Register(
    name :: String,
    kind :: x86.RegisterKind,
    number :: Int,
    size :: Int,
  )
  method (reg :: x86.Register).to_string() :: String
  enum x86.RegisterKind
  | gpr
  | gpr_high
  | segment
  | control
  | debug
  | x87
  | mmx
  | xmm
  | ymm
  | zmm
  | mask
  | ip
  | no_index
){
  A register, with its @rhombus(name) (as Intel syntax
  spells it, such as @rhombus("rax"), @rhombus("r8d"), or
  @rhombus("st(1)")), its @rhombus(kind), its
  @rhombus(number) as an instruction encodes it, and its
  @rhombus(size) in bits. The
  @rhombus(x86.Register.to_string) method produces its
  @rhombus(name); as a value, a register prints with a
  @tt{%} in front, as in AT&T syntax, such as @tt{%rax}.

  The decoder produces one preallocated register for each
  name (so that decoding allocates none), but registers
  compare structurally with @rhombus(==) all the same. The
  kinds are:
  @itemlist(
    @item{@rhombus(#'gpr): a general-purpose register, of
    64, 32, 16, or 8 bits, numbered from 0 to 15 (such as
    @tt{rax}, @tt{r9d}, @tt{si}, or @tt{spl}), where an
    8-bit register numbered 4 through 7 is @tt{spl},
    @tt{bpl}, @tt{sil}, or @tt{dil};},

    @item{@rhombus(#'gpr_high): one of @tt{ah}, @tt{ch},
    @tt{dh}, and @tt{bh}, which are numbered 4 through 7, as
    an instruction without a REX prefix encodes them;},

    @item{@rhombus(#'segment): a segment register (@tt{es},
    @tt{cs}, @tt{ss}, @tt{ds}, @tt{fs}, or @tt{gs}, numbered
    0 through 5), of 16 bits;},

    @item{@rhombus(#'control) and @rhombus(#'debug): one of
    @tt{cr0} through @tt{cr15} or of @tt{dr0} through
    @tt{dr15};},

    @item{@rhombus(#'x87): one of the x87 stack registers,
    @tt{st(0)} through @tt{st(7)}, of 80 bits;},

    @item{@rhombus(#'mmx): one of @tt{mm0} through
    @tt{mm7};},

    @item{@rhombus(#'xmm), @rhombus(#'ymm), and
    @rhombus(#'zmm): a vector register of 128, 256, or 512
    bits, numbered from 0 to 31;},

    @item{@rhombus(#'mask): one of AVX-512's mask registers,
    @tt{k0} through @tt{k7};},

    @item{@rhombus(#'ip): the instruction pointer, @tt{rip}
    or @tt{eip}, as the base of a memory operand; and},

    @item{@rhombus(#'no_index): @tt{riz} or @tt{eiz}, the
    pseudo-register that stands for a SIB byte without an
    index, as the index of a memory operand.})

  @examples(
    ~eval: x86_eval
    ~repl:
      def r = x86.register_by_name("r8d")
      r
      [r.kind, r.number, r.size]
      x86.register_by_name("xmm17").number
      r == x86.Register("r8d", #'gpr, 8, 32)
  )
}

@doc(
  fun x86.register_by_name(name :: String) :: maybe(x86.Register)
){
  Produces the register named @rhombus(name) (without a
  @tt{%}), such as @rhombus("rax") or @rhombus("st(1)"), or
  @rhombus(#false) if there is no such register.
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-values"){Immediates and Targets}

@doc(
  class x86.Immediate(value :: Int || x86.Symbolic, size :: Int)
){
  An immediate operand, whose @rhombus(value) is the number
  in its field or an @rhombus(x86.Symbolic, ~class) from
  @rhombus(x86.Instruction.symbolize), and whose
  @rhombus(size) is the size of its field in bytes (or
  @rhombus(0) for the implicit 1 of a shift, which is not
  printed). The number is sign-extended from the field,
  except for an immediate that the instruction does not
  sign-extend, which is unsigned: an 8-bit immediate such as
  a shift count, a port, or the abort code of @tt{xabort},
  and the immediates that the instruction zero-extends (the
  16-bit ones of @tt{ret} and @tt{lret}, and both of
  @tt{enter}). Unlike this library, LLVM shows the latter as
  negative when their top bits are set (as in
  @tt{retq $-1}), but its assembler accepts either.

  A negative value usually prints as such (such as
  @tt{$-0x8}), but like LLVM, the printer shows a 16- or
  32-bit immediate as unsigned if it is as wide as the
  operand size of an instruction that has forms for other
  operand sizes (as in @tt{andl $0xfffffff0, %eax}).
}

@doc(
  class x86.Relative(
    target :: Int.in(0, 0xFFFFFFFFFFFFFFFF) || x86.Symbolic,
  )
){
  The target of a relative branch, as an absolute address
  (i.e., the address of the end of the instruction plus its
  offset, modulo 2@superscript{64} in 64-bit mode or
  2@superscript{32} in 32-bit mode), or as an
  @rhombus(x86.Symbolic, ~class) from
  @rhombus(x86.Instruction.symbolize). It prints as the
  address in hexadecimal, without a @tt{$}, as
  @tt{llvm-objdump} prints it; see @secref("x86-printing")
  for why such text does not generally reassemble to the
  same bytes. Like LLVM, the decoder does not truncate the
  target of a branch with a 16-bit operand size to 16 bits.
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-memory"){Memory Operands}

@doc(
  class x86.Memory(
    ~segment: segment :: maybe(x86.Register) = #false,
    ~base: base :: maybe(x86.Register) = #false,
    ~index: index :: maybe(x86.Register) = #false,
    ~scale: scale :: Int.in(1, 8) = 1,
    ~disp: disp :: Int || x86.Symbolic = 0,
    ~size: size :: maybe(Int) = #false,
    ~broadcast: broadcast :: maybe(Int) = #false,
  )
  method (mem :: x86.Memory).with_segment(
    seg :: maybe(x86.Register),
  ) :: x86.Memory
  method (mem :: x86.Memory).with_disp(
    d :: Int || x86.Symbolic,
  ) :: x86.Memory
  method (mem :: x86.Memory).with_size(
    sz :: maybe(Int),
  ) :: x86.Memory
){
  A memory operand, at the address @rhombus(base) +
  @rhombus(index) × @rhombus(scale) + @rhombus(disp) in the
  @rhombus(segment), which prints as
  @tt{%fs:-0x8(%rax,%rcx,4)} in AT&T syntax and as
  @tt{dword ptr fs:[rax + 4*rcx - 0x8]} in Intel syntax (for
  a @rhombus(size) of @rhombus(32)). More specifically:
  @itemlist(
    @item{The @rhombus(segment) is an explicit segment
    register: that of a segment-override prefix that applies
    to the operand, or the fixed @tt{%es} of a string
    instruction's destination; otherwise, it is
    @rhombus(#false).},

    @item{The @rhombus(base) is a general-purpose register,
    @tt{rip} or @tt{eip} (for a RIP-relative operand, whose
    @rhombus(disp) is relative to the end of the
    instruction), or @rhombus(#false).},

    @item{The @rhombus(index) is a general-purpose register,
    @tt{riz} or @tt{eiz} (for a SIB byte without an index,
    where the other fields do not imply it), a vector
    register (for the VSIB addressing of gathers and
    scatters), or @rhombus(#false); and the
    @rhombus(scale) is 1, 2, 4, or 8.},

    @item{The @rhombus(disp) is the displacement,
    sign-extended (except for a memory offset of fewer than
    64 bits, as of a @tt{mov} with @tt{0xA1} in 32-bit mode,
    and a 16-bit absolute address, which are unsigned), or
    an @rhombus(x86.Symbolic, ~class) from
    @rhombus(x86.Instruction.symbolize); with EVEX, it is
    the displacement after scaling.},

    @item{The @rhombus(size) is the size of the access in
    bits, which Intel syntax shows (as @tt{byte ptr} through
    @tt{zmmword ptr}, including @tt{fword ptr} for 48 bits
    and @tt{tbyte ptr} for 80), or @rhombus(#false) if the
    operand has none (as for @tt{lea}) or its size is not
    fixed.},

    @item{The @rhombus(broadcast) is the number of elements
    of an EVEX broadcast (the @italic{n} of
    @tt{{1to@italic{n}}}), in which case the @rhombus(size)
    is that of one element, or @rhombus(#false).})

  The @rhombus(x86.Memory.with_segment),
  @rhombus(x86.Memory.with_disp), and
  @rhombus(x86.Memory.with_size) methods produce a memory
  operand like @rhombus(mem), but with the given
  @rhombus(segment), @rhombus(disp), or @rhombus(size),
  respectively.

  @examples(
    ~eval: x86_eval
    ~repl:
      def gather = x86.decode(#"\x62\xF2\xFD\x49\x92\x04\xC8")
      gather.to_string()
      gather.operands[1]
      def bcast = x86.decode(#"\x62\xF1\x7C\x58\x58\x00")
      bcast.to_string(~syntax: #'intel)
      bcast.operands[2]
  )
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-evex"){EVEX Operands}

@doc(
  class x86.Masked(
    operand :: x86.Register || x86.Memory,
    mask :: x86.Register,
    zeroing :: Boolean,
  )
){
  The first operand (usually the destination) of an EVEX
  instruction, @rhombus(operand), with a @rhombus(mask)
  register, and whether the instruction sets the elements
  that the mask excludes to zero (if @rhombus(zeroing) is
  true, as @tt{{z}} shows) or leaves them unchanged (if it
  is false). It prints as @tt{%zmm0 {%k1} {z}} in AT&T
  syntax and as @tt{zmm0 {k1} {z}} in Intel syntax.

  The decoder produces a masked operand only for an
  instruction whose encoding has a mask (i.e., one other
  than @tt{k0}, which means no mask) or zeroing; with
  @tt{k0}, zeroing does nothing, and is not printed (since
  LLVM's assembler does not accept @tt{{z}} without a
  mask).
}

@doc(
  class x86.Rounding(mode :: x86.RoundingMode)
  enum x86.RoundingMode
  | rn_sae
  | rd_sae
  | ru_sae
  | rz_sae
  | sae
){
  The static rounding mode of an EVEX instruction (which
  also suppresses floating-point exceptions), or the
  suppression of exceptions alone (@rhombus(#'sae)), which
  print as @tt{{rn-sae}}, @tt{{rd-sae}}, @tt{{ru-sae}},
  @tt{{rz-sae}}, and @tt{{sae}}. It appears among the
  operands where LLVM's Intel syntax puts it (e.g., after
  the sources, but before a trailing immediate), and so in
  AT&T syntax, where the order is reversed, before them.

  @examples(
    ~eval: x86_eval
    ~repl:
      def vadd = x86.decode(#"\x62\xF1\x7C\x99\x58\xC1")
      vadd.operands
  )
}
