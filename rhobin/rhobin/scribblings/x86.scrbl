#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/x86/decode open
      rhobin/x86/text open
      rhobin/x86/visitor open
      rhombus open)

@title(~style: #'toc, ~tag: "x86"){x86 Instructions}

@docmodule(~open, rhobin/x86)

The @rhombusmodname(rhobin/x86) library decodes and prints
x86 instructions, in 64-bit mode (x86-64) and in 32-bit
mode.

The library has no data structure for an instruction.
Instead, each instruction is a call to a method of a
@tech(~key: "x86 visitor"){visitor}, with the instruction's
parts as arguments:
@itemlist(
  @item{The calls come from @rhombus(decode), for a single
  instruction, or from @rhombus(decode_all), for a range of
  bytes. Both return what the visitor's methods return.},

  @item{The visitor is a @rhombus(TextPrinter, ~class),
  which returns the instruction's assembly text; a
  @rhombus(NotationPrinter, ~class), which returns the parts
  of that text; or a program's own subclass of
  @rhombus(InstructionVisitor, ~class), which returns
  whatever the program needs.})

The parts of an instruction, such as its operands, are
plain, immutable data.

The library covers most of what LLVM's disassembler decodes,
including AVX-512, and prints LLVM's syntax, in AT&T or
Intel style. It has these limits:
@itemlist(
  @item{It knows nothing of object files or symbols. A
  client, such as a disassembler of whole objects (see
  @secref("disasm")), decides which bytes to decode, and
  what to call the addresses that they refer to.},

  @item{It has no 16-bit mode, and does not decode a few
  extensions, such as APX and AMX.
  @secref("x86-unsupported") lists them.})

@local_table_of_contents(~style: #'#{immediate-only})

@include_section("x86/guide.scrbl")
@include_section("x86/reference.scrbl")
