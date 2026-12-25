#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/decode open
      rhobin/llvm/function_visitor open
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

@title(~tag: "llvm-visitors"){Visitors}

A @deftech{visitor} is an instance of
@rhombus(ModuleVisitor, ~class), whose methods visit the
parts of a module, other than the bodies of functions; each
body is visited by the methods of a
@rhombus(FunctionVisitor, ~class), which the module's
visitor returns from its @rhombus(ModuleVisitor.define)
method. By default, every method does nothing and returns
@rhombus(#false), so a subclass needs to override only the
ones that matter to it.

What a method returns stands for the thing that it visited,
and is passed back wherever that thing is an operand; that
is, the result of @rhombus(ModuleVisitor.int) is what
@rhombus(FunctionVisitor.binary) later receives for that
integer. This applies to constants, metadata nodes, global
values, blocks, and the results of instructions (as well as
parameters, by @rhombus(FunctionVisitor.param)); the results
of other methods are ignored. Each visitor chooses its own
representation: for the builders, it is a @tech{handle}, and
for a visitor that has no use for operands, it can be
@rhombus(#false) for everything.

For example, the following visitor collects the names of the
functions that each function calls. Its
@rhombus(function, ~datum) method makes the name of a
function its representation, and since every other value is
represented by @rhombus(#false), so is the callee of a call
unless it is a function.

@examples(
  ~eval: llvm_eval
  ~defn:
    class CallGraphBody(callees :: MutableMap, caller):
      extends FunctionVisitor
      override method call(type, callee, args, ~& options):
        when callee
        | callees[caller] := (callees[caller] :: List).add(callee)
        #false
    class CallGraph():
      extends ModuleVisitor
      field callees :: MutableMap: MutableMap{}
      override method function(name, type, ~& options):
        name
      override method define(function, ~param_names: names = #false):
        callees[function] := []
        CallGraphBody(callees, function)
      override method finish():
        callees.snapshot()
)

Passing it to @rhombus(decode), along with a module in which
@tt{f} calls @tt{g} and @tt{h}, and @tt{g} calls itself:

@examples(
  ~eval: llvm_eval
  ~defn:
    def calls_bytes:
      def void_fn = Type.Function(#'void)
      def out = Port.Output.open_bytes()
      def mb = ModuleBuilder(out)
      def [f, g, h]:
        for List (name in ["f", "g", "h"]):
          mb.function(name, void_fn)
      for ([caller, callees] in [[f, [g, h]], [g, [g]]]):
        def fb = mb.define(caller)
        fb.position_at_end(fb.block())
        for (callee in callees): fb.call(void_fn, callee, [])
        fb.ret_void()
      mb.finish()
      out.get_bytes()
  ~repl:
    decode(calls_bytes, CallGraph())
)

@//=============================================================================
@section(~tag: "llvm-order"){Order and Forward References}

Since the operands of a method are the results of other
calls, a thing is visited before whatever refers to it. More
specifically, @rhombus(decode) visits the parts of a module
in this order:
@itemlist(
  @item{the module's properties (such as its target triple),
  module assembly, and comdats;},

  @item{all global values, in the order of the file, without
  the constants that belong to them;},

  @item{those constants (such as initializers), each
  constant preceded by its operands, with
  @rhombus(ModuleVisitor.set_initializer) and the like;},

  @item{the module's metadata nodes, its named metadata, and
  the metadata attachments of global values; and},

  @item{the bodies of functions. In each, all the blocks are
  created first, and then filled in order; the constants and
  metadata nodes that only this function uses are visited
  before their first use.})

A constant is visited only if something uses it, and once
for the module or for each function that uses it. The
decoder can call @rhombus(ModuleVisitor.define) early, for a
function whose blocks have their addresses taken by a
constant (see @rhombus(ModuleVisitor.block_address)).

Some things cannot be visited before what refers to them: a
value that a phi receives from later in a loop, for
instance, or a metadata node in a cycle. In place of such a
thing, a visitor receives a @deftech{forward reference},
which it returned from @rhombus(FunctionVisitor.forward) or
@rhombus(ModuleVisitor.forward_metadata), and which is
followed, once the thing itself has been visited, by a call
to @rhombus(FunctionVisitor.resolve) or
@rhombus(ModuleVisitor.resolve_metadata) with both.

Neither the builders nor the text printer require exactly
this order; a compiler can visit things in any order in
which operands come first, and can fill the bodies of
several functions at the same time. The exceptions are that
a @rhombus(TextPrinter, ~class) needs the data layout before
any function or call (see
@rhombus(ModuleVisitor.set_datalayout)), and a
@rhombus(ModuleBuilder, ~class) needs a comdat before the
global values in it.

@//=============================================================================
@section(~tag: "llvm-names"){Names}

A global value, identified struct, parameter, block, or
instruction's result has a name, or is unnamed, in which
case textual IR refers to it by a number (such as @tt{@"@"0}
or @tt{%1}); a visitor receives @rhombus(#false) as the name
of the latter. An empty name is the same as none, since
bitcode cannot tell them apart. In contrast, the name of a
comdat or of named metadata can be empty.

Names are byte strings rather than strings, since LLVM gives
them no particular encoding (in particular, it does not
require them to be UTF-8), and so are the names of sections
and partitions, the strings of metadata, the keys and values
of string attributes, the tags of operand bundles, inline
assembly, and a module's source file name. A visitor always
receives an @rhombus(ImmutableBytes, ~annot) from
@rhombus(decode), exactly as it is in the file. For
convenience, however, wherever an annotation below says
@rhombus(Bytes || ReadableString, ~annot), the builders and
text printer accept a mutable byte string (which they copy)
or a string (which they encode as UTF-8), too, and so do the
constructors of types and attributes. The names of things
that LLVM or a target defines (such as metadata kinds,
synchronization scopes, and target CPUs) are strings.
