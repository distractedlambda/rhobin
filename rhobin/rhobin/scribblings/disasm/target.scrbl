#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/disasm/decode open
      rhobin/disasm/target open
      rhobin/disasm/visitor open
      rhombus open)

@title(~tag: "disasm-targets"){Targets}

@docmodule(~open, rhobin/disasm/target)

These enumerations describe what is disassembled, as in the
arguments of @rhombus(ListingVisitor.set_target).

@doc(
  enum Arch
  | aarch64
  | x86_64
  | x86
){
  The architecture of code:

  @table(
    [@elem{Value}, @elem{Architecture}, @elem{Decoder}],
    [@rhombus(#'aarch64), @elem{AArch64 (arm64)}, @rhombusmodname(rhobin/aarch64)],
    [@rhombus(#'x86_64), @elem{x86 in its 64-bit mode}, @rhombusmodname(rhobin/x86)],
    [@rhombus(#'x86), @elem{x86 in its 32-bit mode}, @rhombusmodname(rhobin/x86)],
  )
}

@doc(
  enum Format
  | elf
  | macho
  | raw
){
  The format of what is disassembled:

  @table(
    [@elem{Value}, @elem{Format}],
    [@rhombus(#'elf), @elem{an ELF object}],
    [@rhombus(#'macho), @elem{a Mach-O object}],
    [@rhombus(#'raw), @elem{raw code, as given to @rhombus(disassemble_raw)}],
  )
}
