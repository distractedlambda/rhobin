#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/data_layout open
      rhobin/llvm/module_visitor open
      rhobin/llvm/type open
      rhombus open)

@title(~tag: "llvm-types"){Types}

@docmodule(~open, rhobin/llvm/type)

Types are plain data, which compare with @rhombus(==), and
whose constructors fail with an error for a type that LLVM
does not allow.

@doc(
  annot.macro 'Type'
){
  Satisfied by a type: an @rhombus(IntType, ~class),
  @rhombus(ByteType, ~class), @rhombus(PtrType, ~class),
  @rhombus(FunctionType, ~class),
  @rhombus(StructType, ~class), @rhombus(ArrayType, ~class),
  @rhombus(VectorType, ~class),
  @rhombus(TargetExtType, ~class), or
  @rhombus(PrimitiveType, ~annot).
}

@doc(
  enum PrimitiveType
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
  enum FloatType
  | half
  | bfloat
  | float
  | double
  | x86_fp80
  | fp128
  | ppc_fp128
){
  The types that have no parameters, each named as in
  textual IR, and the floating-point types among them,
  respectively.

  The type @rhombus(#'x86_amx) is that of an AMX tile
  register on x86, which only a few intrinsics take or
  return. It can be an element of a struct, but not of an
  array or vector, nor the type of a global variable or of a
  value that is loaded or stored; it has no zero value (see
  @rhombus(ModuleVisitor.null)) either.
}

@doc(
  class IntType(bits :: Int.in(1, 8388608))
  def i1 :: IntType = IntType(1)
  def i8 :: IntType = IntType(8)
  def i16 :: IntType = IntType(16)
  def i32 :: IntType = IntType(32)
  def i64 :: IntType = IntType(64)
){
  An integer type of the given width (@tt{i@italic{bits}}),
  which is at most 2@superscript{23}, as in LLVM; and the
  most common integer types.
}

@doc(
  class ByteType(bits :: Int.in(1, 8388608))
){
  A byte type of the given width (@tt{b@italic{bits}}),
  which, as for @rhombus(IntType, ~class), is at most
  2@superscript{23}. A value of a byte type is raw memory:
  each of its bits is an integer bit, part of a pointer, or
  poison, so that a program can copy memory (e.g., to lower
  @tt{memcpy} to a load and a store) without knowing what
  the memory holds. Only the integer values of a byte type
  have constants (see @rhombus(ModuleVisitor.byte)).
}

@doc(
  class PtrType(addrspace :: Int.in(0, 0xFFFFFF) = 0)
  def ptr :: PtrType = PtrType()
){
  The (opaque) pointer type of an address space (@tt{ptr} or
  @tt{ptr addrspace(@italic{n})}), and that of address space
  @rhombus(0).
}

@doc(
  class FunctionType(
    ret :: Type,
    params :: List.of(Type) = [],
    ~vararg: vararg :: Boolean = #false)
){
  A function type, with the result type @rhombus(ret) and
  the parameter types @rhombus(params), followed by variadic
  arguments iff @rhombus(vararg) is @rhombus(#true). The
  result type cannot be @rhombus(#'label),
  @rhombus(#'metadata), or a function type, and a parameter
  type cannot be @rhombus(#'void), @rhombus(#'label), or a
  function type.
}

@doc(
  class StructType(
    elements :: maybe(List.of(Type)) = [],
    ~packed: packed :: Boolean = #false,
    ~name: name :: maybe(Bytes || ReadableString) = #false)
){
  A struct type (@tt{{ ... }}, or @tt{<{ ... }>} when
  @rhombus(packed)). An element type can be anything other
  than @rhombus(#'void), @rhombus(#'label),
  @rhombus(#'metadata), @rhombus(#'token), or a function
  type.

  Without a @rhombus(name), it is a literal struct type,
  which is the same as any other with the same
  @rhombus(elements) and @rhombus(packed). With one, it is
  an identified struct type (@tt{%@italic{name}} in textual
  IR), which is distinct from any type of another name, even
  one with the same elements. The type nevertheless includes
  its definition, so that a program that needs to refer to
  the type again keeps the instance (or constructs an equal
  one), and there is no need to declare it separately. A
  module cannot have different types of the same name;
  adding the second is an error. A struct cannot contain
  itself, other than by way of a pointer, which does not say
  what it points to.

  If the @rhombus(elements) are @rhombus(#false), the type
  is an opaque struct (@tt{%@italic{name} = type opaque}),
  which cannot be @rhombus(packed). LLVM also allows opaque
  structs without names, which this library considers to be
  all the same.
}

@doc(
  class ArrayType(length :: Nat, element :: Type)
  class VectorType(
    length :: PosInt,
    element :: IntType || PtrType || FloatType
      || ByteType || TargetExtType,
    ~scalable: scalable :: Boolean = #false)
){
  An array type (@tt{[@italic{length} x @italic{element}]}),
  whose @rhombus(element) type is as for
  @rhombus(StructType, ~class) but cannot be
  @rhombus(#'x86_amx), and a vector type
  (@tt{<@italic{length} x @italic{element}>}, or @tt{<vscale
  x @italic{length} x @italic{element}>} when
  @rhombus(scalable)), whose @rhombus(length) must be less
  than 2@superscript{32}. A scalable vector has a multiple
  of @rhombus(length) elements, which is fixed only at run
  time.

  The @rhombus(element) of a vector can be a target
  extension type only if LLVM allows that type in vectors
  (as described for @rhombus(TargetExtType, ~class)); the
  constructor fails with an error otherwise.
}

@doc(
  class TargetExtType(
    name :: String,
    types :: List.of(Type) = [],
    ints :: List.of(Int.in(0, 0xFFFFFFFF)) = [])
){
  A target extension type (@tt{target("@italic{name}", ...)}
  in textual IR), which a target defines, with the type
  parameters @rhombus(types) and the (unsigned, 32-bit)
  integer parameters @rhombus(ints). Two such types are the
  same iff their names and parameters are.

  LLVM treats a target extension type as opaque, except that
  it gives the types of some names properties, which this
  library mirrors as LLVM 23 defines them: a type has a
  @tt{zeroinitializer} (see @rhombus(ModuleVisitor.null))
  only if its name is @tt{aarch64.svcount},
  @tt{riscv.vector.tuple}, @tt{wasm.funcref},
  @tt{wasm.externref}, or one that starts with @tt{spirv.}
  (other than @tt{spirv.Image}, @tt{spirv.SignedImage},
  @tt{spirv.Type}, @tt{spirv.IntegralConstant},
  @tt{spirv.Literal}, and @tt{spirv.Padding}); only
  @tt{llvm.test.vectorelement} can be an element of a
  vector; and only @tt{aarch64.svcount} and
  @tt{riscv.vector.tuple} are scalable, as for
  @rhombus(ModuleVisitor.const_gep). A type of any other
  name has none of these properties. LLVM likewise gives the
  types of some names a size (see
  @rhombus(DataLayout, ~class)): those above (other than
  @tt{spirv.IntegralConstant} and @tt{spirv.Literal}), any
  other whose name starts with @tt{spirv.} or @tt{dx.}, and
  @tt{amdgcn.named.barrier}.

  LLVM also requires the types of some names to have
  particular numbers of parameters: @tt{aarch64.svcount} has
  none, @tt{riscv.vector.tuple} one type and one integer,
  @tt{amdgcn.named.barrier} one integer and no types, and
  @tt{amdgpu.stridemark} at most one integer and no types.
  The constructor fails with an error otherwise.

  @margin_note{Since the properties of a target extension
  type are particular to a version of LLVM, a module builder
  may accept a use of a type unknown to this library that a
  newer LLVM rejects, or reject one that it would accept.}
}
