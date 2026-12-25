#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/x86
      rhobin/x86/decode
      rhobin/x86/encoding
      rhobin/x86/field
      rhobin/x86/operand
      rhobin/x86/register
      rhobin/x86/text
      rhobin/x86/visitor)

@title(~style: #'toc, ~tag: "x86-reference"){x86 Reference}

The @rhombusmodname(rhobin/x86) module, from the package
@tt{rhobin-x86-lib}, reexports all of the modules below.
Each can also be imported on its own, and a program can
depend on only the packages that it uses.

@table(
  [@elem{Visitors}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/x86/visitor), @secref("x86-visitor"), @tt{rhobin-x86-common-lib}],
  [@rhombusmodname(rhobin/x86/field), @secref("x86-symbolization"), @tt{rhobin-x86-common-lib}],
)

@table(
  [@elem{Input and output}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/x86/decode), @secref("x86-decoding"), @tt{rhobin-x86-decode-lib}],
  [@rhombusmodname(rhobin/x86/text), @secref("x86-printing"), @tt{rhobin-x86-text-lib}],
)

@table(
  [@elem{Data}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/x86/register), @secref("x86-registers"), @tt{rhobin-x86-common-lib}],
  [@rhombusmodname(rhobin/x86/operand), @secref("x86-operands"), @tt{rhobin-x86-common-lib}],
  [@rhombusmodname(rhobin/x86/encoding), @secref("x86-encodings"), @tt{rhobin-x86-common-lib}],
)

@local_table_of_contents()

@include_section("visitors.scrbl")
@include_section("visitor.scrbl")
@include_section("field.scrbl")
@include_section("decode.scrbl")
@include_section("text.scrbl")
@include_section("register.scrbl")
@include_section("operand.scrbl")
@include_section("encoding.scrbl")
