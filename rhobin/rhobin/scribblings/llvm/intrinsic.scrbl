#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/intrinsic open
      rhobin/llvm/module_visitor open
      rhobin/llvm/type open
      rhombus open)

@(def llvm_eval = make_rhombus_eval())

@examples(
  ~eval: llvm_eval
  ~hidden:
    import rhobin/llvm open
)

@title(~tag: "llvm-intrinsics"){Intrinsics}

@docmodule(~open, rhobin/llvm/intrinsic)

An intrinsic is declared like any other function, by
@rhombus(ModuleVisitor.function) or
@rhombus(ModuleBuilder.declare_function), with a name that
starts with @tt{llvm.}. It needs no attributes, since LLVM
gives it the right ones when it reads the module.

@doc(
  fun intrinsic_name(
    base :: Bytes || ReadableString,
    types :: List.of(Type) = []
  ) :: ImmutableBytes
){
  Returns the name of an intrinsic that is overloaded for
  the @rhombus(types), each of which adds a suffix to the
  @rhombus(base) (such as @tt{.i32}).

  The @rhombus(types) are those that LLVM's documentation of
  the intrinsic calls overloaded, in the order in which they
  occur in its type (starting with the result). This library
  does not know the intrinsics, so it cannot check them.

  It is an error if one of the @rhombus(types) is or
  contains @rhombus(#'label), @rhombus(#'token), or an
  opaque struct without a name.

  @examples(
    ~eval: llvm_eval
    ~repl:
      intrinsic_name("llvm.trap")
      intrinsic_name("llvm.umax", [i32])
      intrinsic_name("llvm.memcpy", [Type.Ptr(), Type.Ptr(), i64])
      intrinsic_name("llvm.sqrt", [Type.Vector(4, #'float)])
  )
}
