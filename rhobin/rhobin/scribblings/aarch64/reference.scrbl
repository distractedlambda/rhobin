#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/aarch64
      rhobin/aarch64/decode
      rhobin/aarch64/memory
      rhobin/aarch64/operand
      rhobin/aarch64/register
      rhobin/aarch64/scalable
      rhobin/aarch64/symbolize
      rhobin/aarch64/system
      rhobin/aarch64/text
      rhobin/aarch64/visitor)

@title(~style: #'toc, ~tag: "aarch64-reference"){AArch64 Reference}

The @rhombusmodname(rhobin/aarch64) module, from the package
@tt{rhobin-aarch64-lib}, reexports all of the modules below.
Each can also be imported on its own, and a program can
depend on only the packages that it uses.

@table(
  [@elem{Visitors}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/aarch64/visitor), @secref("aarch64-visitor"), @tt{rhobin-aarch64-common-lib}],
  [@rhombusmodname(rhobin/aarch64/symbolize), @secref("aarch64-symbolization"), @tt{rhobin-aarch64-common-lib}],
)

@table(
  [@elem{Input and output}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/aarch64/decode), @secref("aarch64-decoding"), @tt{rhobin-aarch64-decode-lib}],
  [@rhombusmodname(rhobin/aarch64/text), @secref("aarch64-text"), @tt{rhobin-aarch64-text-lib}],
)

@table(
  [@elem{Data}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/aarch64/operand), @secref("aarch64-operands"), @tt{rhobin-aarch64-common-lib}],
  [@rhombusmodname(rhobin/aarch64/register), @secref("aarch64-registers"), @tt{rhobin-aarch64-common-lib}],
  [@rhombusmodname(rhobin/aarch64/scalable), @secref("aarch64-scalable"), @tt{rhobin-aarch64-common-lib}],
  [@rhombusmodname(rhobin/aarch64/memory), @secref("aarch64-memory"), @tt{rhobin-aarch64-common-lib}],
  [@rhombusmodname(rhobin/aarch64/system), @secref("aarch64-system"), @tt{rhobin-aarch64-common-lib}],
)

@local_table_of_contents()

@include_section("visitors.scrbl")
@include_section("visitor.scrbl")
@include_section("symbolize.scrbl")
@include_section("decode.scrbl")
@include_section("text.scrbl")
@include_section("operand.scrbl")
@include_section("register.scrbl")
@include_section("scalable.scrbl")
@include_section("memory.scrbl")
@include_section("system.scrbl")
