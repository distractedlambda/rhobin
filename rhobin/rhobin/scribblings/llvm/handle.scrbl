#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/handle open
      rhobin/llvm/type open
      rhombus open:
        except: Block)

@title(~tag: "llvm-handles"){Handles}

@docmodule(~open, rhobin/llvm/handle)

A @deftech{handle} is a small object that a method of a
builder returns, to stand for the thing that the method
added to the module, and to pass to other methods of the
same module's builders.

@doc(
  interface Value
  property (v :: Value).type :: Type
  property (v :: Value).name :: maybe(ImmutableBytes)
  interface Metadata
  interface Block
  property (b :: Block).name :: maybe(ImmutableBytes)
){
  The @tech{handles} that stand for a value (a constant, a
  global value, a parameter, the result of an instruction,
  or metadata as an operand), for metadata (a node, or a
  @rhombus(DIArgList, ~datum) of a function), and for a
  block, respectively. The text printer's methods return
  objects that satisfy these annotations, too, though a
  handle can be used only with the module that it was made
  for.

  The @rhombus(Value.type) property is the value's type;
  that of a global value is @tt{ptr} in its address space.
  The @rhombus(Value.name) property is the name of a global
  value, parameter, or instruction's result, or
  @rhombus(#false) if it has none (as for constants), and
  @rhombus(Block.name) is that of a block. A name is the one
  that the value or block actually has, which can differ
  from the one that was asked for (see
  @rhombus(FunctionBuilder, ~class)).

  Equal constants of a module have the same handle, and so
  do equal nodes of metadata (unless they are distinct), as
  in LLVM.
}
