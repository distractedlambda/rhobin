#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/llvm/data_layout open
      rhobin/llvm/module_visitor open
      rhobin/llvm/type open
      rhombus open)

@title(~tag: "llvm-types"){Types}

@docmodule(~open, rhobin/llvm/type)

Types are plain data, which compare with @rhombus(==). Their
constructors fail with an error for a type that LLVM does
not allow.

@doc(
  enum Type
  | void
  | half
  | bfloat
  | float
  | double
  | x86_fp80
  | fp128
  | ppc_fp128
  | label
  | metadata
  | token
  | x86_amx
  | ~is_a Type.Int
  | ~is_a Type.Byte
  | ~is_a Type.Ptr
  | ~is_a Type.Function
  | ~is_a Type.Struct
  | ~is_a Type.Array
  | ~is_a Type.Vector
  | ~is_a Type.TargetExt
){
  A type: a symbol for one that has no parameters, named as
  in textual IR, or else an instance of one of the classes
  below.

  The type @rhombus(#'x86_amx) is that of an AMX tile
  register on x86, which only a few intrinsics take or
  return. It can be an element of a struct, but not of an
  array or vector, nor the type of a global variable or of a
  value that is loaded or stored. It has no zero value (see
  @rhombus(ModuleVisitor.null)).
}

@//=============================================================================
@section(~tag: "llvm-types-scalar"){Scalar Types}

@doc(
  class Type.Int(bits :: Int.in(1, 8388608))
  def i1 :: Type.Int = Type.Int(1)
  def i8 :: Type.Int = Type.Int(8)
  def i16 :: Type.Int = Type.Int(16)
  def i32 :: Type.Int = Type.Int(32)
  def i64 :: Type.Int = Type.Int(64)
){
  An integer type of the given width (@tt{i@italic{bits}}),
  which is at most 2@superscript{23}, as in LLVM; and the
  most common integer types.
}

@doc(
  enum Type.Float
  | half
  | bfloat
  | float
  | double
  | x86_fp80
  | fp128
  | ppc_fp128
){
  The floating-point types, which are among the symbols of
  @rhombus(Type, ~annot).
}

@doc(
  class Type.Ptr(addrspace :: Int.in(0, 0xFFFFFF) = 0)
){
  The (opaque) pointer type of an address space (@tt{ptr} or
  @tt{ptr addrspace(@italic{n})}).
}

@doc(
  class Type.Byte(bits :: Int.in(1, 8388608))
){
  A byte type of the given width (@tt{b@italic{bits}}),
  which is at most 2@superscript{23}.

  A value of a byte type is raw memory: each of its bits is
  an integer bit, part of a pointer, or poison. A program
  can thus copy memory without knowing what it holds (e.g.,
  to lower @tt{memcpy} to a load and a store). Only the
  integer values have constants (see
  @rhombus(ModuleVisitor.byte)).
}

@//=============================================================================
@section(~tag: "llvm-types-compound"){Function, Aggregate, and Vector Types}

@doc(
  class Type.Function(
    ret :: Type,
    params :: List.of(Type) = [],
    ~vararg: vararg :: Boolean = #false)
){
  A function type, with the result type @rhombus(ret) and
  the parameter types @rhombus(params), followed by variadic
  arguments iff @rhombus(vararg) is @rhombus(#true).

  @itemlist(
    @item{The result type cannot be @rhombus(#'label),
    @rhombus(#'metadata), or a function type.},

    @item{A parameter type cannot be @rhombus(#'void),
    @rhombus(#'label), or a function type.})
}

@doc(
  class Type.Struct(
    elements :: maybe(List.of(Type)) = [],
    ~packed: packed :: Boolean = #false,
    ~name: name :: maybe(Bytes || ReadableString) = #false)
){
  A struct type (@tt{{ ... }}, or @tt{<{ ... }>} when
  @rhombus(packed)). An element type can be anything other
  than @rhombus(#'void), @rhombus(#'label),
  @rhombus(#'metadata), @rhombus(#'token), or a function
  type.

  There are three kinds of struct types:
  @itemlist(
    @item{@bold{Literal}, without a @rhombus(name). It is
    the same as any other with the same @rhombus(elements)
    and @rhombus(packed).},

    @item{@bold{Identified}, with a @rhombus(name)
    (@tt{%@italic{name}}). It is distinct from any type of
    another name, even one with the same elements.},

    @item{@bold{Opaque}, if the @rhombus(elements) are
    @rhombus(#false) (@tt{%@italic{name} = type opaque}). It
    cannot be @rhombus(packed). LLVM also allows opaque
    structs without names, which this library considers to
    be all the same.})

  An identified struct type includes its definition, so
  there is no need to declare it separately. A program that
  needs to refer to it again keeps the instance, or
  constructs an equal one. A module cannot have different
  types of the same name, and adding the second is an error.

  A struct cannot contain itself, other than by way of a
  pointer, which does not say what it points to.
}

@doc(
  class Type.Array(length :: Nat, element :: Type)
){
  An array type (@tt{[@italic{length} x @italic{element}]}).
  The @rhombus(element) type is as for
  @rhombus(Type.Struct, ~class), but cannot be
  @rhombus(#'x86_amx).
}

@doc(
  class Type.Vector(
    length :: PosInt,
    element :: Type.Int || Type.Ptr || Type.Float
      || Type.Byte || Type.TargetExt,
    ~scalable: scalable :: Boolean = #false)
){
  A vector type (@tt{<@italic{length} x @italic{element}>}),
  whose @rhombus(length) must be less than
  2@superscript{32}.

  A @rhombus(scalable) vector (@tt{<vscale x @italic{length}
  x @italic{element}>}) has a multiple of @rhombus(length)
  elements, which is fixed only at run time.

  The @rhombus(element) can be a target extension type only
  if LLVM allows that type in vectors (see
  @rhombus(Type.TargetExt, ~class)).
}

@//=============================================================================
@section(~tag: "llvm-types-target"){Target Extension Types}

@doc(
  class Type.TargetExt(
    name :: String,
    types :: List.of(Type) = [],
    ints :: List.of(Int.in(0, 0xFFFFFFFF)) = [])
){
  A type that a target defines (@tt{target("@italic{name}",
  ...)}), with the type parameters @rhombus(types) and the
  (unsigned, 32-bit) integer parameters @rhombus(ints). Two
  such types are the same iff their names and parameters
  are.

  LLVM treats a target extension type as opaque, except that
  it gives the types of some names these properties:
  @itemlist(
    @item{@bold{zero}: it has a @tt{zeroinitializer} (see
    @rhombus(ModuleVisitor.null));},

    @item{@bold{size}: it has a size (see
    @rhombus(DataLayout, ~class));},

    @item{@bold{element}: it can be an element of a vector;
    and},

    @item{@bold{scalable}: it is scalable, as for
    @rhombus(ModuleVisitor.const_gep).})

  This library mirrors them as LLVM 23 defines them:
  @table(
    [@elem{Name}, @elem{Properties}],
    [@tt{aarch64.svcount}, @elem{zero, size, scalable}],
    [@tt{riscv.vector.tuple}, @elem{zero, size, scalable}],
    [@elem{@tt{wasm.funcref}, @tt{wasm.externref}}, @elem{zero, size}],
    [@elem{@tt{spirv.IntegralConstant}, @tt{spirv.Literal}}, @elem{none}],
    [@elem{@tt{spirv.Image}, @tt{spirv.SignedImage}, @tt{spirv.Type}, @tt{spirv.Padding}}, @elem{size}],
    [@elem{any other @tt{spirv.@italic{...}}}, @elem{zero, size}],
    [@elem{any @tt{dx.@italic{...}}}, @elem{size}],
    [@tt{amdgcn.named.barrier}, @elem{size}],
    [@tt{llvm.test.vectorelement}, @elem{size, element}],
    [@elem{any other name}, @elem{none}],
  )

  The constructor fails with an error if a type of one of
  the following names does not have the number of parameters
  that LLVM requires:
  @table(
    [@elem{Name}, @elem{Types}, @elem{Integers}],
    [@tt{aarch64.svcount}, @elem{0}, @elem{0}],
    [@tt{riscv.vector.tuple}, @elem{1}, @elem{1}],
    [@tt{amdgcn.named.barrier}, @elem{0}, @elem{1}],
    [@tt{amdgpu.stridemark}, @elem{0}, @elem{0 or 1}],
  )

  Since the properties of a target extension type are
  particular to a version of LLVM, a module builder may
  accept a use of a type unknown to this library that a
  newer LLVM rejects, or reject one that it would accept.
}
