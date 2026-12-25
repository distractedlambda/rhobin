#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/decode open
      rhobin/aarch64/symbolize open
      rhobin/aarch64/text open
      rhobin/aarch64/visitor open
      rhombus open)

@title(~style: #'toc, ~tag: "aarch64"){AArch64 Instructions}

@docmodule(~open, rhobin/aarch64)

The @rhombusmodname(rhobin/aarch64) library decodes and
prints the instructions of A64, the 64-bit instruction set
of the Arm architecture. It does so without LLVM, whose
syntax it follows.

The library has no data structure for an instruction.
Instead, an instruction is a call to a method of a
@tech(~key: "AArch64 visitor"){visitor}, with the
instruction's opcode and operands:
@itemlist(
  @item{The call comes from @rhombus(decode), for the
  instruction that a 32-bit word encodes, or from
  @rhombus(decode_all), for each word of a byte string.},

  @item{The visitor is a @rhombus(TextPrinter, ~class),
  which returns the instruction as assembly text, or a
  program's own subclass of
  @rhombus(InstructionVisitor, ~class), which returns
  whatever the program needs.})

The decoder covers all of A64 as LLVM 23 knows it, including
Advanced SIMD, SVE, and SME (see
@secref("aarch64-coverage")). The library has these limits:
@itemlist(
  @item{It knows nothing of object files or symbols. Its
  client chooses which words to decode, and can show
  addresses as symbols with @rhombus(symbolize). The library
  of @secref("disasm") does both for whole objects.},

  @item{It does not assemble instructions, or parse their
  text.})

@local_table_of_contents(~style: #'#{immediate-only})

@include_section("aarch64/guide.scrbl")
@include_section("aarch64/reference.scrbl")
