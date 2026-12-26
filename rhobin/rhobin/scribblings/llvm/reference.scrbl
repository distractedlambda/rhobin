#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/llvm
      rhobin/llvm/attribute
      rhobin/llvm/builder
      rhobin/llvm/data_layout
      rhobin/llvm/debug_info
      rhobin/llvm/decode
      rhobin/llvm/dwarf
      rhobin/llvm/function_visitor
      rhobin/llvm/global
      rhobin/llvm/handle
      rhobin/llvm/intrinsic
      rhobin/llvm/module_visitor
      rhobin/llvm/operation
      rhobin/llvm/text
      rhobin/llvm/type)

@title(~style: #'toc, ~tag: "llvm-reference"){LLVM IR Reference}

The @rhombusmodname(rhobin/llvm) module, from the package
@tt{rhobin-llvm-lib}, reexports all of the modules below.
Each can also be imported on its own, and a program can
depend on only the packages that it uses.

@table(
  [@elem{Visitors}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/llvm/module_visitor), @secref("llvm-module"), @tt{rhobin-llvm-common-lib}],
  [@rhombusmodname(rhobin/llvm/function_visitor), @secref("llvm-instructions"), @tt{rhobin-llvm-common-lib}],
  [@rhombusmodname(rhobin/llvm/debug_info), @secref("llvm-debug-info"), @tt{rhobin-llvm-common-lib}],
)

@table(
  [@elem{Input and output}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/llvm/decode), @secref("llvm-decoding"), @tt{rhobin-llvm-decode-lib}],
  [@rhombusmodname(rhobin/llvm/builder), @secref("llvm-builders"), @tt{rhobin-llvm-builder-lib}],
  [@rhombusmodname(rhobin/llvm/text), @secref("llvm-text"), @tt{rhobin-llvm-text-lib}],
  [@rhombusmodname(rhobin/llvm/handle), @secref("llvm-handles"), @tt{rhobin-llvm-common-lib}],
)

@table(
  [@elem{Data}, @elem{Section}, @elem{Package}],
  [@rhombusmodname(rhobin/llvm/type), @secref("llvm-types"), @tt{rhobin-llvm-common-lib}],
  [@rhombusmodname(rhobin/llvm/data_layout), @secref("llvm-data-layouts"), @tt{rhobin-llvm-common-lib}],
  [@rhombusmodname(rhobin/llvm/global), @secref("llvm-global-properties"), @tt{rhobin-llvm-common-lib}],
  [@rhombusmodname(rhobin/llvm/attribute), @secref("llvm-attributes"), @tt{rhobin-llvm-common-lib}],
  [@rhombusmodname(rhobin/llvm/intrinsic), @secref("llvm-intrinsics"), @tt{rhobin-llvm-common-lib}],
  [@rhombusmodname(rhobin/llvm/operation), @secref("llvm-instruction-enums"), @tt{rhobin-llvm-common-lib}],
  [@rhombusmodname(rhobin/llvm/dwarf), @secref("llvm-dwarf"), @tt{rhobin-llvm-common-lib}],
)

@local_table_of_contents()

@include_section("visitors.scrbl")
@include_section("module_visitor.scrbl")
@include_section("function_visitor.scrbl")
@include_section("debug_info.scrbl")
@include_section("decode.scrbl")
@include_section("builder.scrbl")
@include_section("text.scrbl")
@include_section("handle.scrbl")
@include_section("type.scrbl")
@include_section("data_layout.scrbl")
@include_section("global.scrbl")
@include_section("attribute.scrbl")
@include_section("intrinsic.scrbl")
@include_section("operation.scrbl")
@include_section("dwarf.scrbl")
