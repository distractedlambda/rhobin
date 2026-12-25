#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/decode open
      rhobin/llvm/module_visitor open
      rhobin/llvm/text open
      rhombus open)

@title(~style: #'toc, ~tag: "llvm"){LLVM IR}

@docmodule(~open, rhobin/llvm)

The @rhombusmodname(rhobin/llvm) library reads and writes
@hyperlink("https://llvm.org/docs/BitCodeFormat.html"){LLVM
bitcode} (the @filepath{.bc} files that @tt{clang -emit-llvm
-c} and @tt{llvm-as} produce), and prints LLVM IR as text
(as in an @filepath{.ll} file). It does so without LLVM
itself.

The library has no data structure for a module. Instead, a
module is a sequence of calls to the methods of a
@tech{visitor}: one for each global value, constant,
metadata node, instruction, and so on. Any source of those
calls can be combined with any visitor:
@itemlist(
  @item{The calls come from @rhombus(decode), for the module
  in a bitcode file, or from a compiler, for the module that
  it generates.},

  @item{The visitor is a @rhombus(ModuleBuilder, ~class),
  which writes the module as bitcode; a
  @rhombus(TextPrinter, ~class), which writes it as textual
  IR; or a program's own subclass of
  @rhombus(ModuleVisitor, ~class), which extracts whatever
  the program needs.})

The library follows LLVM 23, and has these limits:
@itemlist(
  @item{It supports only opaque pointers (the single
  @tt{ptr} type of each address space), so it cannot decode
  bitcode with typed pointers, which LLVM wrote by default
  before version 15. @secref("llvm-unsupported") lists what
  else it cannot decode.},

  @item{It prints textual IR, but cannot parse it.})

@local_table_of_contents(~style: #'#{immediate-only})

@include_section("llvm/guide.scrbl")
@include_section("llvm/reference.scrbl")
