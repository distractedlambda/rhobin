#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/data_layout open
      rhobin/llvm/function_visitor open
      rhobin/llvm/handle open
      rhobin/llvm/module_visitor open
      rhobin/llvm/type open
      rhombus open:
        except: Block)

@title(~tag: "llvm-builders"){Builders}

@docmodule(~open, rhobin/llvm/builder)

A @deftech{module builder} and a @deftech{function builder}
are visitors that write bitcode. The methods that they
inherit from @rhombus(ModuleVisitor, ~class) and
@rhombus(FunctionVisitor, ~class) return @tech{handles} to
the things that they add to the module. This section
describes the methods and properties that only builders
have, which help with generating code.

See @secref("llvm-guide-writing") and
@secref("llvm-guide-control-flow") for examples.

@//=============================================================================
@section(~tag: "llvm-builder-checks"){Checks}

The builders check their arguments as far as the bitcode
format and LLVM's reader require. For instance, a method
fails with an error if an operand does not have the type
that the instruction implies, a name is already in use, a
flag is not allowed on the operation, or a type is one that
LLVM does not allow there. A call that fails adds nothing.

A module that is written successfully may still be invalid
IR in other respects, which LLVM's verifier (e.g., @tt{opt
-passes=verify}) reports, such as a phi that is not at the
start of its block, or a use that is not dominated by its
definition.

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
  @rhombus(out) as a bitcode file and flushes it. Nothing is
  written before then, since a bitcode file starts with
  things (such as its table of types) that depend on
  everything else.

  The other arguments are the same as calling
  @rhombus(ModuleVisitor.set_source_filename),
  @rhombus(ModuleVisitor.set_triple), and
  @rhombus(ModuleVisitor.set_datalayout).

  Finishing fails with an error if
  @itemlist(
    @item{an alias has no aliasee, or an ifunc has no
    resolver;},

    @item{a @tech{forward reference} is not resolved;},

    @item{a function's body is incomplete, as described for
    @rhombus(FunctionBuilder, ~class); or},

    @item{the module has already been finished.})
}

@doc(
  method (mb :: ModuleBuilder).named_global(
    name :: Bytes || ReadableString
  ) :: maybe(Value)
){
  Returns the global value that has the given
  @rhombus(name), or @rhombus(#false) if the module has
  none. A compiler can use this to declare a function only
  when it is first used, for instance.
}

@doc(
  method (mb :: ModuleBuilder).fresh_name(
    base :: Bytes || ReadableString
  ) :: Bytes
){
  Returns a name that no global value of the module has, and
  reserves it for a value that is added later. The result is
  the @rhombus(base) if that is free, and otherwise the
  @rhombus(base) followed by a period and a number (e.g.,
  @rhombus(#"str.1") for @rhombus("str")), as in LLVM.

  A module builder makes the names of global values unique
  only on request, since they are significant beyond the
  module (to a linker, for instance). Adding a value under a
  name that is taken is an error.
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

  @itemlist(
    @item{Without a @rhombus(name), the variable is unnamed,
    and is shared by every call with the same contents and
    address space.},

    @item{With a @rhombus(name), the variable is not shared,
    and @rhombus(ModuleBuilder.fresh_name) makes its name
    from the given one. All of a module's strings can thus
    be named after @rhombus(".str"), as by clang.})
}

@//=============================================================================
@section(~tag: "llvm-function-builders"){Function Builders}

@doc(
  class FunctionBuilder():
    extends FunctionVisitor
    constructor ~none
){
  A @tech{function builder}, which the
  @rhombus(ModuleVisitor.define) method of a
  @rhombus(ModuleBuilder, ~class) returns for the body of a
  function. It starts with no blocks and no insertion point.

  Names of parameters, blocks, and results of instructions
  are made unique within the function, as in LLVM: one that
  is taken gets a number appended (e.g., @rhombus(#"x1") for
  @rhombus("x")).

  The body is complete if
  @itemlist(
    @item{there is at least one block;},

    @item{every block ends with a @tech{terminator};},

    @item{every @tech{forward reference} is resolved; and},

    @item{all @tech{debug records} precede an instruction.})

  @rhombus(FunctionVisitor.finish) fails with an error if it
  is not. Calling that method is optional, since the module
  builder's @rhombus(ModuleVisitor.finish) checks the same.
}

@doc(
  property (fb :: FunctionBuilder).function :: Value
  property (fb :: FunctionBuilder).params :: List.of(Value)
){
  The function whose body this is, and its parameters.
}

@doc(
  method (fb :: FunctionBuilder).position_at_start(
    block :: Block
  ) :: Void
){
  Sets the insertion point to the start of the
  @rhombus(block), as
  @rhombus(FunctionVisitor.position_at_end) does to its end.

  Instructions inserted there come before those that the
  block already had, but stay in the order in which they are
  inserted. This suits the allocas of an entry block, for
  instance, which a compiler may generate after the entry
  block is otherwise complete.
}

@doc(
  property (fb :: FunctionBuilder).insertion_block
    :: maybe(Block)
){
  The block of the insertion point, or @rhombus(#false) if
  there is none.
}

@doc(
  method (fb :: FunctionBuilder).is_terminated(
    block :: maybe(Block) = #false
  ) :: Boolean
){
  Reports whether the @rhombus(block), or else the insertion
  block, ends with a @tech{terminator}. A compiler can use
  this to avoid adding a branch after a return, for
  instance.
}

@doc(
  method (fb :: FunctionBuilder).move_block_to_end(
    block :: Block
  ) :: Void
){
  Moves a block after all others in the order in which
  blocks are listed, where the first is the entry block.

  This is useful for a block that is added early, but
  belongs after the blocks that are generated in the
  meantime, such as the block that a loop exits to, which
  the loop's branches refer to.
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
  of @rhombus(FunctionVisitor.phi).

  This permits a phi to be inserted before the values that
  flow into it exist, as for a loop's induction variable,
  without a @tech{forward reference}.
}
