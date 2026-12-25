#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/elf
      rhobin/elf/builder
      rhobin/elf/decode
      rhobin/elf/handle
      rhobin/elf/header
      rhobin/elf/section
      rhobin/elf/symbol
      rhobin/elf/visitor)

@title(~style: #'toc, ~tag: "elf-reference"){ELF Reference}

The @rhombusmodname(rhobin/elf) module, from the package
@tt{rhobin-elf-lib}, reexports all of the modules below.
Each can also be imported on its own, and a program can
depend on only the packages that it uses.

@table(
  [@elem{Visitors}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/elf/visitor), @secref("elf-visitor"), @tt{rhobin-elf-common-lib}],
)

@table(
  [@elem{Input and output}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/elf/decode), @secref("elf-decoding"), @tt{rhobin-elf-decode-lib}],
  [@rhombusmodname(rhobin/elf/builder), @secref("elf-builders"), @tt{rhobin-elf-builder-lib}],
  [@rhombusmodname(rhobin/elf/handle), @secref("elf-handles"), @tt{rhobin-elf-common-lib}],
)

@table(
  [@elem{Data}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/elf/header), @secref("elf-header"), @tt{rhobin-elf-common-lib}],
  [@rhombusmodname(rhobin/elf/section), @secref("elf-sections"), @tt{rhobin-elf-common-lib}],
  [@rhombusmodname(rhobin/elf/symbol), @secref("elf-symbols"), @tt{rhobin-elf-common-lib}],
)

@local_table_of_contents()

@include_section("visitors.scrbl")
@include_section("visitor.scrbl")
@include_section("decode.scrbl")
@include_section("builder.scrbl")
@include_section("handle.scrbl")
@include_section("header.scrbl")
@include_section("section.scrbl")
@include_section("symbol.scrbl")
