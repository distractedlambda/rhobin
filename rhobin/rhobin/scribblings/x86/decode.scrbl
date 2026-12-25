#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/x86/decode open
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

@title(~tag: "x86-decoding"){Decoding}

@docmodule(~open, rhobin/x86/decode)

@doc(
  fun decode(
    bstr :: Bytes,
    visitor :: InstructionVisitor,
    ~start: start :: Nat = 0,
    ~end: end :: Nat = bstr.length(),
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~mode: mode :: Any.of(64, 32) = 64,
  )
){
  Decodes one instruction of @rhombus(bstr), visits it with
  the @rhombus(visitor), and returns what the visitor's
  method returns. The method is
  @rhombus(InstructionVisitor.instruction), or
  @rhombus(InstructionVisitor.unknown) if the bytes do not
  decode (see @secref("x86-unknown")).

  The other arguments are:
  @itemlist(
    @item{@rhombus(start) is where the instruction starts in
    @rhombus(bstr), and @rhombus(end) is where the bytes
    that can belong to it end. The next instruction is at
    @rhombus(start) plus the length of the bytes that the
    method receives.},

    @item{@rhombus(address) is the address of the
    instruction, which the target of a relative branch is
    relative to. Targets are computed modulo
    2@superscript{64} in 64-bit mode, and modulo
    2@superscript{32} in 32-bit mode.},

    @item{@rhombus(mode) is the mode to decode in: 64-bit or
    32-bit.})

  It is an error if
  @itemlist(
    @item{the range from @rhombus(start) to @rhombus(end) is
    empty;},

    @item{@rhombus(end) exceeds the length of
    @rhombus(bstr); or},

    @item{@rhombus(address) exceeds 2@superscript{32} - 1 in
    32-bit mode.})

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\xC3", TextPrinter())
      decode(#"\xEB\xFE", TextPrinter(), ~address: 0x1000)
      decode(#"\xEB\xFC", TextPrinter())
      decode(#"\xEB\xFC", TextPrinter(), ~mode: 32)
      decode(#"\x40", TextPrinter(), ~mode: 32)
  )
}

@doc(
  fun decode_all(
    bstr :: Bytes,
    visitor :: InstructionVisitor,
    ~start: start :: Nat = 0,
    ~end: end :: Nat = bstr.length(),
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~mode: mode :: Any.of(64, 32) = 64,
  ) :: List
){
  Decodes the instructions of @rhombus(bstr) from
  @rhombus(start) up to @rhombus(end), one after another, as
  by @rhombus(decode). It returns a list of what the
  @rhombus(visitor)'s methods return for them, which is
  empty for an empty range.

  The visited bytes cover the range exactly, since bytes
  that do not decode are visited too.

  The first instruction is at the @rhombus(address), and
  each other one follows the one before it. Addresses wrap
  around to @rhombus(0) after 2@superscript{64} - 1, or
  after 2@superscript{32} - 1 in 32-bit mode.

  It is an error if
  @itemlist(
    @item{@rhombus(start) exceeds @rhombus(end);},

    @item{@rhombus(end) exceeds the length of
    @rhombus(bstr); or},

    @item{@rhombus(address) exceeds 2@superscript{32} - 1 in
    32-bit mode.})

  @examples(
    ~eval: x86_eval
    ~repl:
      decode_all(#"\x55\x48\x89\xE5\x5D\xC3\x0F", TextPrinter())
  )
}

@//=============================================================================
@section(~tag: "x86-unknown"){Bytes That Do Not Decode}

Decoding never fails on a nonempty range of bytes. Bytes
that do not begin an instruction that this library knows are
visited by @rhombus(InstructionVisitor.unknown), which
receives:
@itemlist(
  @item{the rest of the range, if its end cuts the
  instruction short; or},

  @item{just the first byte otherwise, so that decoding can
  resume at the next one.})

The second case includes an undefined or unsupported opcode,
an instruction that is invalid as encoded, and an
instruction longer than 15 bytes. The last can only happen
with redundant prefixes, and is invalid on the processor,
too.

@examples(
  ~eval: x86_eval
  ~defn:
    class Lengths():
      extends InstructionVisitor
      override method instruction(address, bytes, mnemonic, operands, encoding):
        [mnemonic, bytes.length()]
      override method unknown(address, bytes):
        [#'unknown, bytes.length()]
  ~repl:
    decode(#"\xE8\x00\x00", Lengths())
    decode(#"\x40", Lengths())
    decode(#"\x0F\x04\x90", Lengths())
    decode(Bytes.make(15, 0x66) ++ #"\x90", Lengths())
)

@//=============================================================================
@section(~tag: "x86-supported"){Supported Instructions}

The decoder covers the instructions that LLVM's disassembler
decodes in the same modes, with few exceptions:
@itemlist(
  @item{@bold{Legacy opcode maps} (the one-byte map, and the
  @tt{0F}, @tt{0F38}, and @tt{0F3A} maps): the
  general-purpose and system instructions, x87, MMX, SSE
  through SSE4.2 (and SSE4a), and extensions such as AES-NI,
  SHA, GFNI, CET, WAITPKG, ENQCMD, RAO-INT, UINTR, FRED,
  SEV-SNP, TDX, and VIA's PadLock.},

  @item{@bold{VEX maps}: AVX, AVX2, FMA, FMA4, F16C, BMI1
  and BMI2, AVX-VNNI (and its INT8 and INT16 variants),
  AVX-IFMA, AVX-NE-CONVERT, VAES, VPCLMULQDQ, GFNI, SM3,
  SM4, SHA512, CMPccXADD, and the VEX-encoded mask-register
  instructions of AVX-512.},

  @item{@bold{EVEX maps} (@tt{0F}, @tt{0F38}, and @tt{0F3A},
  plus AVX512-FP16's maps 5 and 6): AVX-512 and its
  extensions, including AVX512-ER. This includes masking and
  zeroing, broadcasts, static rounding and suppression of
  exceptions, compressed 8-bit displacements, the vector
  registers 16 through 31, and gathers and scatters.})

The tables of the opcode maps were checked against LLVM's
disassembler over every value of the fields that select an
instruction. The decoder and printer were checked against
LLVM's assembler and disassembler over random encodings and
compiler output.

@//=============================================================================
@section(~tag: "x86-unsupported"){Unsupported Instructions}

There is no 16-bit mode, although 16-bit operand and address
sizes are decoded in the other two modes.

The following are visited as unknown bytes:
@itemlist(
  @item{APX: the REX2 prefix, EVEX map 4, the extended
  general-purpose registers, and EVEX-promoted
  instructions;},

  @item{AMX;},

  @item{XOP and TBM;},

  @item{3DNow!, except @tt{femms};},

  @item{Key Locker;},

  @item{AVX512-PF, whose instructions LLVM still decodes;},

  @item{@tt{vp2intersect} and AVX512-BMM;},

  @item{@tt{vpermil2ps} and @tt{vpermil2pd}; and},

  @item{far branches with an immediate pointer (@tt{ljmp}
  and @tt{lcall} with a selector and an offset), which exist
  only outside 64-bit mode.})

@//=============================================================================
@section(~tag: "x86-decoding-choices"){Differences from LLVM and Processors}

Where LLVM's disassembler and the processor disagree about
an encoding that no compiler emits, the decoder mostly
follows LLVM. The encodings that it decodes are thus
essentially those that LLVM's disassembler accepts. This
section lists the choices that matter.

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-decoding-prefixes"){Legacy and REX Prefixes}

@itemlist(
  @item{Of several segment-override prefixes, the last
  applies. So does the last of @tt{0xF2} and @tt{0xF3}.},

  @item{A REX prefix applies only immediately before the
  opcode. A legacy prefix after it voids it.},

  @item{Where @tt{0xF2}, @tt{0xF3}, or @tt{0x66} selects no
  form of an instruction, or a form that is invalid with the
  instruction's ModRM byte, the form without the prefix is
  selected. A @tt{0x66} is then an operand-size prefix.},

  @item{In 64-bit mode, relative jumps and near returns take
  @tt{0x66} as an operand-size prefix, as in LLVM and on
  AMD's processors, but not on Intel's. Near calls and
  indirect jumps ignore it, as in LLVM and on Intel's
  processors, but not on AMD's.})

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-decoding-vex"){VEX and EVEX Prefixes}

These choices are the same as LLVM's:
@itemlist(
  @item{The prefixes @tt{0x66}, @tt{0xF2}, @tt{0xF3}, and
  REX are accepted before a VEX or EVEX prefix. A @tt{0x66}
  or REX is ignored, and the others are shown as @tt{repne}
  or @tt{rep}.},

  @item{A @tt{lock} prefix before a VEX or EVEX prefix is
  rejected, as an unknown byte.},

  @item{A VEX or EVEX prefix is rejected if its @tt{vvvv}
  (or @tt{V'}) field names a register that the instruction
  does not use.},

  @item{An EVEX @tt{L'L} of 3 is taken as 512 bits.},

  @item{Outside 64-bit mode, @tt{0xC4}, @tt{0xC5}, and
  @tt{0x62} begin a VEX or EVEX prefix only if the next byte
  is at least @tt{0xC0}, which @tt{les}, @tt{lds}, and
  @tt{bound} cannot have. The top bit of @tt{vvvv} is then
  ignored, but it still must be clear if the instruction
  does not use @tt{vvvv}.})

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-decoding-llvm"){Deliberate Differences from LLVM}

Outside 64-bit mode:
@itemlist(
  @item{The register of an @tt{is4} immediate (as in FMA4
  and @tt{vblendvps}) is taken from only three bits. LLVM
  shows the nonexistent @tt{xmm8} through @tt{xmm15}.},

  @item{A VEX or EVEX form whose W bit selects a 64-bit
  general-purpose register is rejected, except where LLVM
  ignores W in a VEX form or in a @tt{vmovd}.},

  @item{These instructions are not decoded, since they exist
  only in 64-bit mode: CMPccXADD, the @tt{fsgsbase}
  instructions, @tt{prefetchit0} and @tt{prefetchit1},
  MOVRS, and @tt{urdmsr} and @tt{uwrmsr}.},

  @item{A 16-bit absolute address (with @tt{0x67}) is
  zero-extended, as on the processor, and its prefix is not
  shown. LLVM sign-extends the address, and shows an
  @tt{addr16} that its assembler takes for part of a
  different instruction.})

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-decoding-memory"){Memory Operands}

@itemlist(
  @item{A SIB byte without an index produces a
  @rhombus(Memory, ~class) whose index is @tt{%riz} (or
  @tt{%eiz}) where the other fields would not otherwise
  imply the SIB byte. This is how LLVM shows it.},

  @item{The @tt{%ds} segment of a string instruction's
  source is left out, as LLVM's assembler leaves it out.})
