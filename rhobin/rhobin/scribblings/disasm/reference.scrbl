#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/disasm
      rhobin/disasm/assembly
      rhobin/disasm/decode
      rhobin/disasm/demangle
      rhobin/disasm/relocation
      rhobin/disasm/target
      rhobin/disasm/text
      rhobin/disasm/visitor)

@title(~style: #'toc, ~tag: "disasm-reference"){Disassembly Reference}

The @rhombusmodname(rhobin/disasm) module, from the package
@tt{rhobin-disasm-lib}, reexports all of the modules below,
and has the @seclink("disasm-command-line"){command line}.
Each module can also be imported on its own, and a program
can depend on only the packages that it uses.

@table(
  [@elem{Visitors}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/disasm/visitor), @secref("disasm-visitor"), @tt{rhobin-disasm-common-lib}],
)

@table(
  [@elem{Input and output}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/disasm/decode), @secref("disasm-disassembling"), @tt{rhobin-disasm-decode-lib}],
  [@rhombusmodname(rhobin/disasm/text), @secref("disasm-text"), @tt{rhobin-disasm-text-lib}],
  [@rhombusmodname(rhobin/disasm/assembly), @secref("disasm-assembly"), @tt{rhobin-disasm-assembly-lib}],
  [@rhombusmodname(rhobin/disasm/demangle), @secref("disasm-demangling"), @tt{rhobin-disasm-text-lib}],
)

@table(
  [@elem{Data}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/disasm/target), @secref("disasm-targets"), @tt{rhobin-disasm-common-lib}],
  [@rhombusmodname(rhobin/disasm/relocation), @secref("disasm-relocations"), @tt{rhobin-disasm-common-lib}],
)

@local_table_of_contents()

@include_section("visitors.scrbl")
@include_section("visitor.scrbl")
@include_section("decode.scrbl")
@include_section("text.scrbl")
@include_section("assembly.scrbl")
@include_section("demangle.scrbl")
@include_section("target.scrbl")
@include_section("relocation.scrbl")
