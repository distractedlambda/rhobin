#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/function_visitor open
      rhobin/llvm/handle open
      rhobin/llvm/type open
      rhombus open:
        except: Block)

@title(~tag: "llvm-handles"){Handles}

@docmodule(~open, rhobin/llvm/handle)

A @deftech{handle} is a small object that a method of a
builder returns, to stand for the thing that the method
added to the module. It can be used only with the module
that it was made for. The text printer's methods return
objects that satisfy the same annotations.

As in LLVM, equal constants of a module have the same
handle, and so do equal nodes of metadata (unless they are
distinct).

@doc(
  interface Value
){
  The @tech{handle} of a value: a constant, a global value,
  a parameter, the result of an instruction, or metadata as
  an operand.
}

@doc(
  property (v :: Value).type :: Type
){
  The value's type. That of a global value is @tt{ptr} in
  its address space.
}

@doc(
  property (v :: Value).name :: maybe(ImmutableBytes)
){
  The name of a global value, parameter, or instruction's
  result, or @rhombus(#false) if it has none (as for
  constants).

  This is the name that the value actually has, which can
  differ from the one that was asked for (see
  @rhombus(FunctionBuilder, ~class)).
}

@doc(
  interface Block
){
  The @tech{handle} of a block.
}

@doc(
  property (b :: Block).name :: maybe(ImmutableBytes)
){
  The name that the block actually has, or @rhombus(#false)
  if it has none, as for @rhombus(Value.name).
}

@doc(
  interface Metadata
){
  The @tech{handle} of metadata: a node, or the result of
  @rhombus(FunctionVisitor.di_arg_list).
}
