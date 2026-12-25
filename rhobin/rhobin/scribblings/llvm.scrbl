#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/decode open
      rhobin/llvm/module_visitor open
      rhobin/llvm/text open
      rhobin/llvm/type open
      rhombus open)

@(def llvm_eval = make_rhombus_eval())

@examples(
  ~eval: llvm_eval
  ~hidden:
    import rhobin/llvm open
)

@title(~style: #'toc, ~tag: "llvm"){LLVM IR}

@docmodule(~open, rhobin/llvm)

The @rhombusmodname(rhobin/llvm) library reads and writes
@hyperlink("https://llvm.org/docs/BitCodeFormat.html"){LLVM bitcode}
(that is, the @filepath{.bc} files produced by @tt{clang
-emit-llvm -c} and @tt{llvm-as}), and prints LLVM IR as text
(as in an @filepath{.ll} file). It does so without LLVM
itself.

The library has no data structure for a module. Instead, a
module is a sequence of calls to the methods of a
@tech{visitor}, one for each global value, constant,
metadata node, instruction, and so on that the module
consists of:
@itemlist(
  @item{the function @rhombus(decode) makes the calls for
  the module in a bitcode file, and a compiler makes those
  for the module that it generates; whereas},

  @item{a @rhombus(ModuleBuilder, ~class) writes the module
  that it is called for as bitcode, a
  @rhombus(TextPrinter, ~class) writes it as textual IR, and
  a program's own subclass of
  @rhombus(ModuleVisitor, ~class) extracts whatever the
  program needs.})

Any of the former can be combined with any of the latter. In
particular, a compiler calls the methods of a
@rhombus(ModuleBuilder, ~class) to generate bitcode, and
@rhombus(decode) with a @rhombus(TextPrinter, ~class) prints
a bitcode file:

@examples(
  ~eval: llvm_eval
  ~defn:
    // The bitcode of a function that adds 1 to its argument.
    def inc_bytes:
      def out = Port.Output.open_bytes()
      def mb = ModuleBuilder(out, ~source_filename: "inc.c")
      def f = mb.function("inc", Type.Function(i32, [i32]))
      def fb = mb.define(f, ~param_names: ["x"])
      def [x] = fb.params
      fb.position_at_end(fb.block("entry"))
      fb.ret(fb.binary(#'add, x, mb.int(i32, 1), ~name: "y"))
      mb.finish()
      out.get_bytes()
  ~repl:
    inc_bytes.length()
    decode(inc_bytes, TextPrinter(Port.Output.current()))
)

Only types (@secref("llvm-types")), attributes
(@secref("llvm-attributes")), and enumerations are plain
data, which compare with @rhombus(==).

The library reads and writes the format of LLVM 23, and
supports only opaque pointers (i.e., the single @tt{ptr}
type of each address space), so it cannot decode bitcode
that uses typed pointers (as LLVM wrote by default before
version 15). It prints textual IR, but cannot parse it.

The @rhombusmodname(rhobin/llvm) module reexports everything
from the modules that the following sections document, each
of which can also be imported on its own. The modules are in
several packages, so that a program can depend on only the
parts that it uses:
@itemlist(
  @item{@tt{rhobin-llvm-decode-lib} has
  @rhombusmodname(rhobin/llvm/decode);},

  @item{@tt{rhobin-llvm-builder-lib} has
  @rhombusmodname(rhobin/llvm/builder);},

  @item{@tt{rhobin-llvm-text-lib} has
  @rhombusmodname(rhobin/llvm/text);},

  @item{@tt{rhobin-llvm-common-lib}, on which those three
  depend, has the others; and},

  @item{@tt{rhobin-llvm-lib} has
  @rhombusmodname(rhobin/llvm) itself, and depends on all of
  them.})

@local_table_of_contents()

@include_section("llvm/visitors.scrbl")
@include_section("llvm/decode.scrbl")
@include_section("llvm/builder.scrbl")
@include_section("llvm/text.scrbl")
@include_section("llvm/module_visitor.scrbl")
@include_section("llvm/function_visitor.scrbl")
@include_section("llvm/debug_info.scrbl")
@include_section("llvm/dwarf.scrbl")
@include_section("llvm/handle.scrbl")
@include_section("llvm/type.scrbl")
@include_section("llvm/data_layout.scrbl")
@include_section("llvm/attribute.scrbl")
@include_section("llvm/global.scrbl")
@include_section("llvm/operation.scrbl")
