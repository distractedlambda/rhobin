#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@title(~style: #'toc, ~tag: "disasm"){Disassembly}

@docmodule(~open, rhobin/disasm)

The @rhombusmodname(rhobin/disasm) library disassembles
relocatable object files, in the manner of @tt{llvm-objdump
-d}: it decodes the code sections of an ELF or Mach-O
object, and presents the instructions in terms of the
object's symbols and relocations. It also disassembles raw
code, such as the output of a JIT compiler, in terms of
whatever symbols a program knows.

The library has no data structure for a disassembled object.
Instead, a disassembly is a sequence of calls to the methods
of a @tech(~key: "disassembly visitor"){visitor}: one for
each section, symbol, label, instruction, and so on. Any
source of those calls can be combined with any visitor:
@itemlist(
  @item{The calls come from @rhombus(disassemble), for an
  object file, or from @rhombus(disassemble_raw), for raw
  code.},

  @item{The visitor is a @rhombus(ListingPrinter, ~class),
  which writes text for people to read, in the style of
  @tt{llvm-objdump}; an @rhombus(AssemblyPrinter, ~class),
  which writes assembly that LLVM's assembler turns back
  into an object with the same contents and relocations; or
  a program's own subclass of
  @rhombus(ListingVisitor, ~class), which extracts whatever
  the program needs.})

The library is a layer over those for object files
(@rhombusmodname(rhobin/elf) and
@rhombusmodname(rhobin/macho)) and for instruction sets
(@rhombusmodname(rhobin/aarch64) and
@rhombusmodname(rhobin/x86)), which know nothing of each
other. It decides which bytes are code, and
@deftech(~key: "symbolization"){symbolizes} the
instructions: where a relocation applies to a field of an
instruction, an expression such as @tt{puts} or
@tt{:lo12:message} takes the place of the field's value, and
other addresses are related to the nearest symbols.

The library has these limits:
@itemlist(
  @item{It disassembles only code for AArch64 and for x86,
  in its 64-bit or 32-bit form.},

  @item{It disassembles only what
  @rhombusmodname(rhobin/elf) and
  @rhombusmodname(rhobin/macho) can read, which are
  relocatable objects, and not executables or shared
  libraries.},

  @item{A few details of an object do not survive
  reassembly, which @secref("disasm-not-preserved") lists.})

@local_table_of_contents(~style: #'#{immediate-only})

@include_section("disasm/guide.scrbl")
@include_section("disasm/command_line.scrbl")
@include_section("disasm/reference.scrbl")
