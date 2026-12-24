#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/decode open
      rhobin/disasm/target open
      rhobin/disasm/visitor open
      rhombus open)

@title(~tag: "disasm-targets"){Targets}

@docmodule(~open, rhobin/disasm/target)

These enumerations are for the arguments of
@rhombus(ListingVisitor.set_target).

@doc(
  enum Arch
  | aarch64
  | x86_64
  | x86
){
  An instruction-set architecture: AArch64
  (@rhombus(#'aarch64)), which
  @rhombusmodname(rhobin/aarch64) decodes, or x86 in its
  64-bit (@rhombus(#'x86_64)) or 32-bit (@rhombus(#'x86))
  mode, which @rhombusmodname(rhobin/x86) decodes.
}

@doc(
  enum Format
  | elf
  | macho
  | raw
){
  What is disassembled: an ELF object (@rhombus(#'elf)), a
  Mach-O object (@rhombus(#'macho)), or raw code
  (@rhombus(#'raw)), as given to
  @rhombus(disassemble_raw).
}
