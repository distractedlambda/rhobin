#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/decode open
      rhobin/llvm/function_visitor open
      rhobin/llvm/handle open
      rhobin/llvm/intrinsic open
      rhobin/llvm/module_visitor open
      rhobin/llvm/text open
      rhobin/llvm/type open
      rhombus open:
        except: Block)

@(def llvm_eval = make_rhombus_eval())

@examples(
  ~eval: llvm_eval
  ~hidden:
    import rhobin/llvm open
)

@title(~tag: "llvm-guide"){LLVM IR Guide}

This guide introduces the library by example.
@secref("llvm-reference") has the details.

@//=============================================================================
@section(~tag: "llvm-guide-writing"){Writing and Printing a Module}

To generate bitcode, make a @rhombus(ModuleBuilder, ~class),
and call a method for each part of the module. A method
returns a @tech{handle} to what it adds, which serves as an
operand of later calls. The following makes the bitcode of a
function that adds 1 to its argument:

@examples(
  ~eval: llvm_eval
  ~defn:
    def inc_bytes:
      def out = Port.Output.open_bytes()
      def mb = ModuleBuilder(out)
      mb.set_source_filename("inc.c")
      def f = mb.function("inc", Type.Function(i32, [i32]))
      def fb = mb.define(f, ~param_names: ["x"])
      def [x] = fb.params
      fb.position_at_end(fb.block("entry"))
      fb.ret(fb.binary(#'add, x, mb.int(i32, 1), ~name: "y"))
      mb.finish()
      out.get_bytes()
  ~repl:
    inc_bytes.length()
)

To print a bitcode file, @rhombus(decode) it with a
@rhombus(TextPrinter, ~class):

@examples(
  ~eval: llvm_eval
  ~repl:
    decode(inc_bytes, TextPrinter(Port.Output.current()))
)

A @rhombus(TextPrinter, ~class) has the same methods for
visiting a module as a @rhombus(ModuleBuilder, ~class), so a
compiler can also call it directly, to print the module that
it generates.

@//=============================================================================
@section(~tag: "llvm-guide-control-flow"){Generating Control Flow}

A @rhombus(FunctionBuilder, ~class) adds instructions at an
insertion point, which can move to any block at any time. A
phi can be completed after the fact, by
@rhombus(FunctionBuilder.add_incoming), and the names of
instructions are made unique. The following defines a
function that adds up the numbers below a positive @tt{n}:

@examples(
  ~eval: llvm_eval
  ~defn:
    fun define_sum(mb):
      def f = mb.function("sum", Type.Function(i32, [i32]))
      def fb = mb.define(f, ~param_names: ["n"])
      def [n] = fb.params
      def entry = fb.block("entry")
      def loop = fb.block("loop")
      def exit = fb.block("exit")
      def zero = mb.int(i32, 0)
      fb.position_at_end(entry)
      fb.br(loop)
      fb.position_at_end(loop)
      def i = fb.phi(i32, [[zero, entry]], ~name: "i")
      def acc = fb.phi(i32, [[zero, entry]], ~name: "acc")
      def acc_next = fb.binary(#'add, acc, i, ~name: "acc")
      def i_next = fb.binary(#'add, i, mb.int(i32, 1), ~name: "i")
      fb.add_incoming(i, i_next, loop)
      fb.add_incoming(acc, acc_next, loop)
      fb.cond_br(fb.icmp(#'eq, i_next, n), exit, loop)
      fb.position_at_end(exit)
      fb.ret(acc_next)
      #void
  ~repl:
    def out = Port.Output.open_bytes()
    def mb = ModuleBuilder(out)
    mb.set_triple("aarch64-unknown-linux-gnu")
    define_sum(mb)
    mb.finish()
    decode(out.get_bytes(), TextPrinter(Port.Output.current()))
)

@//=============================================================================
@section(~tag: "llvm-guide-declaring"){Declaring Functions on Demand}

A compiler often finds out which functions it needs only
while it generates the body of another, above all for the
runtime functions and intrinsics that implement an
operation. A @rhombus(FunctionBuilder, ~class) therefore
gives access to its @rhombus(module, ~datum), where
@rhombus(ModuleBuilder.declare_function) finds a function by
its name, or else declares it. The following generates a
call of an intrinsic, given only the function builder:

@examples(
  ~eval: llvm_eval
  ~defn:
    fun umax(fb :: FunctionBuilder, x :: Value, y :: Value):
      def type = Type.Function(x.type, [x.type, x.type])
      def name = intrinsic_name("llvm.umax", [x.type])
      fb.call(type, fb.module.declare_function(name, type), [x, y])
)

Its first call for a type declares the intrinsic, and later
ones, in this function or another, use that declaration:

@examples(
  ~eval: llvm_eval
  ~defn:
    fun define_umax3(mb):
      def f = mb.function("umax3", Type.Function(i32, [i32, i32, i32]))
      def fb = mb.define(f, ~param_names: ["x", "y", "z"])
      def [x, y, z] = fb.params
      fb.position_at_end(fb.block("entry"))
      fb.ret(umax(fb, umax(fb, x, y), z))
      #void
  ~repl:
    def out = Port.Output.open_bytes()
    def mb = ModuleBuilder(out)
    define_umax3(mb)
    mb.finish()
    decode(out.get_bytes(), TextPrinter(Port.Output.current()))
)

If a function of that name already exists but does not have
the given type, for instance, that is an error.

@//=============================================================================
@section(~tag: "llvm-guide-reading"){Extracting Information from a Module}

To read a module, define a subclass of
@rhombus(ModuleVisitor, ~class) that overrides the methods
for the parts that matter, and pass an instance to
@rhombus(decode). Whatever a method returns is passed back
wherever the thing that it visited is an operand.

For example, the following visitor collects the names of the
functions that each function calls. Its
@rhombus(function, ~datum) method returns the function's
name. Every other method returns @rhombus(#false) by
default, so the callee of a call is @rhombus(#false) unless
it is a function.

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
        CallGraphBody(this, callees, function)
      override method finish():
        callees.snapshot()
)

Here is its result for a module in which @tt{f} calls @tt{g}
and @tt{h}, and @tt{g} calls itself:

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
