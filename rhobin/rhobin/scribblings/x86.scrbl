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

@title(~style: #'toc, ~tag: "x86"){x86 Instructions}

@docmodule(~open, rhobin/x86)

The @rhombusmodname(rhobin/x86) library decodes and prints
x86 instructions, in 64-bit mode (x86-64) and in 32-bit
mode. It knows nothing about object files or symbols; it
maps bytes to instructions, and instructions to assembly
text, and leaves it to its clients (such as a disassembler
of whole objects) to decide which bytes to decode and what
to call the addresses they refer to.

The library has no data structure for an instruction.
Instead, the decoder calls a method of a
@tech(~key: "x86 visitor"){visitor} for each instruction,
with its parts as arguments, and returns what the method
returns:
@itemlist(
  @item{the functions @rhombus(decode) and
  @rhombus(decode_all) make the calls for one instruction or
  for a range of bytes, whereas},

  @item{a @rhombus(TextPrinter, ~class) returns the text of
  the instruction that it is called for, a
  @rhombus(NotationPrinter, ~class) returns its
  @rhombus(Notation, ~class), and a program's own subclass
  of @rhombus(InstructionVisitor, ~class) returns whatever
  the program needs.})

So, decoding with a @rhombus(TextPrinter, ~class)
disassembles:

@examples(
  ~eval: x86_eval
  ~repl:
    decode(#"\x48\x8B\x44\x24\x08", TextPrinter())
    decode(#"\x48\x8B\x44\x24\x08", TextPrinter(~syntax: #'intel))
    decode_all(#"\x55\x48\x89\xE5\x5D\xC3", TextPrinter())
)

The parts of an instruction are plain data, which is
immutable: its bytes, its mnemonic, its operands (see
@secref("x86-operands") and @secref("x86-registers")), and
the details of its encoding (see @secref("x86-encodings")).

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
are not decoded at all, but are visited as unknown bytes
instead: APX (the REX2 prefix, EVEX map 4, the extended
general-purpose registers, and EVEX-promoted instructions),
AMX, XOP and TBM, 3DNow! (except @tt{femms}), Key Locker,
AVX512-PF (whose instructions LLVM still decodes),
@tt{vp2intersect}, AVX512-BMM, @tt{vpermil2ps} and
@tt{vpermil2pd}, and far branches with an immediate pointer
(@tt{ljmp} and @tt{lcall} with a selector and an offset,
which exist only outside 64-bit mode).

The @rhombusmodname(rhobin/x86) module reexports everything
from the modules that the following sections document, each
of which can also be imported on its own. The modules are in
several packages, so that a program can depend on only the
parts that it uses:
@itemlist(
  @item{@tt{rhobin-x86-decode-lib} has
  @rhombusmodname(rhobin/x86/decode);},

  @item{@tt{rhobin-x86-text-lib} has
  @rhombusmodname(rhobin/x86/text);},

  @item{@tt{rhobin-x86-common-lib}, on which those two
  depend, has the others; and},

  @item{@tt{rhobin-x86-lib} has @rhombusmodname(rhobin/x86)
  itself, and depends on all of them.})

@local_table_of_contents()

@include_section("x86/visitor.scrbl")
@include_section("x86/decode.scrbl")
@include_section("x86/text.scrbl")
@include_section("x86/field.scrbl")
@include_section("x86/operand.scrbl")
@include_section("x86/register.scrbl")
@include_section("x86/encoding.scrbl")
