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

@title(~style: #'toc, ~tag: "aarch64"){AArch64 Instructions}

@docmodule(~open, rhobin/aarch64)

The @rhombusmodname(rhobin/aarch64) library decodes and
prints the instructions of A64, the 64-bit instruction set
of the Arm architecture. It knows nothing about object files
or symbols; it maps 32-bit words to instructions, and
instructions to assembly text, and leaves it to its clients
(such as a disassembler of whole objects; see
@secref("disasm")) to decide which words to decode and what
to call the addresses they refer to.

The library has no data structure for an instruction.
Instead, @rhombus(decode) calls a method of an
@rhombus(InstructionVisitor, ~class) with the parts of the
instruction that a word encodes, and returns what the method
does. A @rhombus(TextPrinter, ~class), for instance, is a
visitor that returns the instruction's text:

@examples(
  ~eval: aarch64_eval
  ~repl:
    decode(0x910003E0, TextPrinter())
    decode(0x910003E0, TextPrinter(~aliases: #false))
)

Only operands (@secref("aarch64-operands")) and enumerations
are plain data, which compare with @rhombus(==).

The decoder covers the whole of A64 as LLVM knows it with
every feature enabled: the base instruction set and its many
extensions (atomics, pointer authentication, memory tagging,
the memory copy and set instructions, and so on), scalar
floating point, Advanced SIMD and the cryptographic
instructions, SVE (through SVE2.2), and SME (through
SME2.2). A word that does not encode an instruction that
this library knows is visited by a method of its own,
@rhombus(InstructionVisitor.unknown), and prints as an
@tt{.inst} directive with the word itself.

The @rhombusmodname(rhobin/aarch64) module reexports
everything from the modules that the following sections
document, each of which can also be imported on its own. The
modules are in several packages, so that a program can
depend on only the parts that it uses:
@itemlist(
  @item{@tt{rhobin-aarch64-decode-lib} has
  @rhombusmodname(rhobin/aarch64/decode);},

  @item{@tt{rhobin-aarch64-text-lib} has
  @rhombusmodname(rhobin/aarch64/text);},

  @item{@tt{rhobin-aarch64-common-lib}, on which those two
  depend, has the others; and},

  @item{@tt{rhobin-aarch64-lib} has
  @rhombusmodname(rhobin/aarch64) itself, and depends on all
  of them.})

@local_table_of_contents()

@include_section("aarch64/overview.scrbl")
@include_section("aarch64/decode.scrbl")
@include_section("aarch64/text.scrbl")
@include_section("aarch64/visitor.scrbl")
@include_section("aarch64/symbolize.scrbl")
@include_section("aarch64/operand.scrbl")
@include_section("aarch64/register.scrbl")
@include_section("aarch64/memory.scrbl")
@include_section("aarch64/scalable.scrbl")
@include_section("aarch64/system.scrbl")
