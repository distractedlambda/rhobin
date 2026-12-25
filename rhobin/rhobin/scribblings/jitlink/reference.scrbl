#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/jitlink
      rhobin/jitlink/elf
      rhobin/jitlink/linker
      rhobin/jitlink/macho)

@title(~style: #'toc, ~tag: "jitlink-reference"){In-Memory Linking Reference}

The @rhombusmodname(rhobin/jitlink) module, from the package
@tt{rhobin-jitlink-lib}, reexports all of the modules below.
Each can also be imported on its own, and a program can
depend on only the packages that it uses. The package of the
linker depends on neither object format.

@table(
  [@elem{Linking}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/jitlink/linker), @secref("jitlink-linker"), @tt{rhobin-jitlink-core-lib}],
)

@table(
  [@elem{Making graphs}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/jitlink/elf), @secref("jitlink-elf"), @tt{rhobin-jitlink-elf-lib}],
  [@rhombusmodname(rhobin/jitlink/macho), @secref("jitlink-macho"), @tt{rhobin-jitlink-macho-lib}],
)

@local_table_of_contents()

@include_section("linker.scrbl")
@include_section("graphs.scrbl")
@include_section("elf.scrbl")
@include_section("macho.scrbl")
