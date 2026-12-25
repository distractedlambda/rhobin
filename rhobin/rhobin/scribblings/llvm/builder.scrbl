#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/data_layout open
      rhobin/llvm/decode open
      rhobin/llvm/function_visitor open
      rhobin/llvm/handle open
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

@title(~tag: "llvm-builders"){Builders}

@docmodule(~open, rhobin/llvm/builder)

A @deftech{module builder} and a @deftech{function builder}
are visitors that write bitcode. They have the methods of
@rhombus(ModuleVisitor, ~class) and
@rhombus(FunctionVisitor, ~class), respectively, which
return @tech{handles} to the things that they add to the
module. Moreover, the builders have some methods and
properties of their own, which help with generating code as
a compiler does: an insertion point can move anywhere, a phi
can be completed after the fact, and names are made unique.

Nothing is written before the module is finished, since a
bitcode file starts with things (such as its table of types)
that depend on everything else.

The builders check their arguments as far as the bitcode
format and LLVM's reader require; that is, a method fails
with an error if an operand does not have the type that the
instruction implies, a name is already in use, a flag is not
allowed on the operation, a type is one that LLVM does not
allow there, and the like. A call that fails adds nothing. A
module that is written successfully may still be invalid IR
in other respects (such as a phi that is not at the start of
its block, or a use that is not dominated by its
definition), which LLVM's verifier (e.g., @tt{opt
-passes=verify}) reports.

@examples(
  ~eval: llvm_eval
  ~defn:
    // Defines `sum`, which adds up the numbers below a
    // positive `n`.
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
    def mb = ModuleBuilder(out, ~triple: "aarch64-unknown-linux-gnu")
    define_sum(mb)
    mb.finish()
    decode(out.get_bytes(), TextPrinter(Port.Output.current()))
)

@//=============================================================================
@section(~tag: "llvm-module-builders"){Module Builders}

@doc(
  class ModuleBuilder():
    extends ModuleVisitor
    constructor (
      out :: Port.Output,
      ~source_filename: source_filename :: Bytes || ReadableString = #"",
      ~triple: triple :: String = "",
      ~datalayout: datalayout :: maybe(DataLayout) = #false)
){
  A @tech{module builder}, whose
  @rhombus(ModuleVisitor.finish) method writes the module to
  @rhombus(out) as a bitcode file and flushes it. The other
  arguments are the same as calling
  @rhombus(ModuleVisitor.set_source_filename),
  @rhombus(ModuleVisitor.set_triple), and
  @rhombus(ModuleVisitor.set_datalayout).

  Finishing fails with an error if the module is incomplete;
  that is, if an alias has no aliasee, an ifunc has no
  resolver, a @tech{forward reference} is not resolved, or a
  function's body is incomplete, as described for
  @rhombus(FunctionBuilder, ~class). Finishing a module that
  has already been finished is an error.
}

@doc(
  method (mb :: ModuleBuilder).named_global(
    name :: Bytes || ReadableString
  ) :: maybe(Value)
  method (mb :: ModuleBuilder).fresh_name(
    base :: Bytes || ReadableString
  ) :: Bytes
){
  The @rhombus(ModuleBuilder.named_global) method returns
  the global value that has the given @rhombus(name), or
  @rhombus(#false) if the module has none, so that a
  compiler can declare a function only when it is first
  used, for instance.

  The @rhombus(ModuleBuilder.fresh_name) method returns a
  name that no global value of the module has, and reserves
  it for a value that is added later: the @rhombus(base) if
  that is free, and otherwise the @rhombus(base) followed by
  a period and a number (e.g., @rhombus(#"str.1") for
  @rhombus("str")), as LLVM makes the names of global values
  unique. Unlike the names of a function's parameters,
  blocks, and instructions, those of global values are
  significant beyond the module (to a linker, for instance),
  so a module builder makes them unique only on request, and
  adding a value under a name that is taken is an error.
}

@doc(
  method (mb :: ModuleBuilder).global_string(
    bstr :: Bytes || ReadableString,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~nul_terminated: nul_terminated :: Boolean = #true,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0
  ) :: Value
){
  Adds a global variable that holds the bytes of
  @rhombus(bstr), followed by a 0 byte if
  @rhombus(nul_terminated), and returns it. Like the strings
  that LLVM's @tt{IRBuilder::CreateGlobalString} makes, the
  variable is private, constant, and @tt{unnamed_addr}, with
  an alignment of 1.

  Without a @rhombus(name), the variable is unnamed, and it
  is shared by every call with the same contents and address
  space. With a @rhombus(name), the variable is named by
  @rhombus(ModuleBuilder.fresh_name) after it (so that,
  e.g., all of a module's strings can be named after
  @rhombus(".str"), as by clang), and is not shared.
}

@//=============================================================================
@section(~tag: "llvm-function-builders"){Function Builders}

@doc(
  class FunctionBuilder():
    extends FunctionVisitor
    constructor ~none
  property (fb :: FunctionBuilder).function :: Value
  property (fb :: FunctionBuilder).params :: List.of(Value)
){
  A @tech{function builder}, which the
  @rhombus(ModuleVisitor.define) method of a
  @rhombus(ModuleBuilder, ~class) returns for the body of a
  function; and the function and its parameters. It starts
  with no blocks and no insertion point.

  Each of the function's parameters, blocks, and results of
  instructions gets a name that none of the others has, if
  it gets one at all: the name that is asked for if that is
  free, and otherwise that name with a number appended
  (e.g., @rhombus(#"x1") for @rhombus("x")), as LLVM makes
  such names unique.

  Its @rhombus(FunctionVisitor.finish) method checks that
  the body is complete, but need not be called, since the
  module builder's @rhombus(ModuleVisitor.finish) checks the
  same. It fails with an error if there are no blocks, if a
  block is empty or does not end with a @tech{terminator},
  if a @tech{forward reference} is not resolved, or if
  @tech{debug records} do not precede an instruction.
}

@doc(
  method (fb :: FunctionBuilder).position_at_start(
    block :: Block
  ) :: Void
  property (fb :: FunctionBuilder).insertion_block
    :: maybe(Block)
  method (fb :: FunctionBuilder).is_terminated(
    block :: maybe(Block) = #false
  ) :: Boolean
  method (fb :: FunctionBuilder).move_block_to_end(
    block :: Block
  ) :: Void
){
  The @rhombus(FunctionBuilder.position_at_start) method
  sets the insertion point to the start of the
  @rhombus(block), as
  @rhombus(FunctionVisitor.position_at_end) does to its end.
  Since each instruction is inserted after the one inserted
  before it at the same position, instructions inserted at
  the start of a block stay in the order in which they are
  inserted, before the instructions that the block already
  had; this suits the allocas of an entry block, for
  instance, which a compiler may generate after the entry
  block is otherwise complete.

  The @rhombus(FunctionBuilder.insertion_block) property is
  the block of the insertion point, or @rhombus(#false) if
  there is none, and @rhombus(FunctionBuilder.is_terminated)
  reports whether the @rhombus(block) (or else the insertion
  block) ends with a @tech{terminator}, so that a compiler
  can avoid adding a branch after a return, for instance.

  Moving a block to the end changes only the order in which
  blocks are listed (where the first is the entry block),
  which is useful for putting a block that is added early
  (such as the block that a loop exits to, which the loop's
  branches refer to) after the blocks that are generated in
  the meantime.
}

@doc(
  method (fb :: FunctionBuilder).add_incoming(
    phi :: Value,
    value :: Value,
    block :: Block
  ) :: Void
){
  Adds an incoming @rhombus(value) from the @rhombus(block)
  to the end of the @rhombus(phi), which must be the result
  of @rhombus(FunctionVisitor.phi). This permits a phi to be
  inserted before the values that flow into it exist, as for
  a loop's induction variable, without a @tech{forward
  reference}.
}
