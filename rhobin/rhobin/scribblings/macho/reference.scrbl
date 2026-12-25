#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/elf
      rhobin/macho
      rhobin/macho/builder
      rhobin/macho/command
      rhobin/macho/decode
      rhobin/macho/handle
      rhobin/macho/header
      rhobin/macho/section
      rhobin/macho/symbol
      rhobin/macho/visitor
      rhombus open)

@title(~style: #'toc, ~tag: "macho-reference"){Mach-O Reference}

The @rhombusmodname(rhobin/macho) module, from the package
@tt{rhobin-macho-lib}, reexports all of the modules below.
Each can also be imported on its own, and a program can
depend on only the packages that it uses.

@table(
  [@elem{Visitors}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/macho/visitor), @secref("macho-object"), @tt{rhobin-macho-common-lib}],
)

@table(
  [@elem{Input and output}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/macho/decode), @secref("macho-decoding"), @tt{rhobin-macho-decode-lib}],
  [@rhombusmodname(rhobin/macho/builder), @secref("macho-builders"), @tt{rhobin-macho-builder-lib}],
  [@rhombusmodname(rhobin/macho/handle), @secref("macho-handles"), @tt{rhobin-macho-common-lib}],
)

@table(
  [@elem{Data}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/macho/header), @secref("macho-header-properties"), @tt{rhobin-macho-common-lib}],
  [@rhombusmodname(rhobin/macho/command), @secref("macho-command-properties"), @tt{rhobin-macho-common-lib}],
  [@rhombusmodname(rhobin/macho/section), @secref("macho-section-properties"), @tt{rhobin-macho-common-lib}],
  [@rhombusmodname(rhobin/macho/symbol), @secref("macho-symbol-properties"), @tt{rhobin-macho-common-lib}],
)

Other libraries, such as @rhombusmodname(rhobin/elf), export
some of the same names. A program that uses several of them
can import them without @rhombus(open, ~impo), and refer to
@rhombus(macho.ObjectVisitor, ~datum), for example.

@local_table_of_contents()

@include_section("visitors.scrbl")
@include_section("visitor.scrbl")
@include_section("decode.scrbl")
@include_section("builder.scrbl")
@include_section("handle.scrbl")
@include_section("header.scrbl")
@include_section("command.scrbl")
@include_section("section.scrbl")
@include_section("symbol.scrbl")
