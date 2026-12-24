#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/operand open
      rhobin/aarch64/register open
      rhombus open:
        except: Name)

@(def aarch64_eval = make_rhombus_eval())

@examples(
  ~eval: aarch64_eval
  ~hidden:
    import rhobin/aarch64 open
)

@title(~tag: "aarch64-registers"){Registers}

@docmodule(~open, rhobin/aarch64/register)

@doc(
  class Reg(kind :: RegKind, number :: Int.in(0, 31)):
    implements Operand
  property (reg :: Reg).is_x :: Boolean
  property (reg :: Reg).is_gpr :: Boolean
  property (reg :: Reg).is_zr :: Boolean
  property (reg :: Reg).is_sp :: Boolean
  enum RegKind
  | x
  | w
  | sp
  | wsp
  | b
  | h
  | s
  | d
  | q
){
  A register, which is either a general-purpose register
  (whose @rhombus(kind) is @rhombus(#'x) or @rhombus(#'w)
  for its 64-bit or 32-bit view, or @rhombus(#'sp) or
  @rhombus(#'wsp) for the stack pointer's) or a scalar view
  of an FP/SIMD register (whose @rhombus(kind) is
  @rhombus(#'b), @rhombus(#'h), @rhombus(#'s),
  @rhombus(#'d), or @rhombus(#'q), by its width). A
  general-purpose register numbered @rhombus(31) is the zero
  register (@tt{xzr} or @tt{wzr}) when its @rhombus(kind) is
  @rhombus(#'x) or @rhombus(#'w), and the stack pointer
  otherwise; it is an error to construct a stack pointer
  with any other @rhombus(number).

  The @rhombus(Reg.is_x) property reports whether
  @rhombus(reg) is a 64-bit general-purpose register
  (including @tt{sp}), @rhombus(Reg.is_gpr) whether it is a
  general-purpose register at all, @rhombus(Reg.is_zr)
  whether it is a zero register, and @rhombus(Reg.is_sp)
  whether it is a stack pointer.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      Reg(#'x, 31).to_string()
      Reg(#'sp, 31).to_string()
      Reg(#'q, 7).to_string()
  )
}

@//=============================================================================
@section(~tag: "aarch64-simd"){Vector Registers}

An Advanced SIMD vector register is described by its number,
the @rhombus(ElemSize, ~annot) of its elements, and (for a
whole register) the number of elements, which together make
up its @deftech{arrangement} (such as @tt{16b} or @tt{2d}).
The scalar views of the same registers (@tt{b0}, @tt{q1},
...) are @rhombus(Reg, ~class)s.

@doc(
  enum ElemSize
  | b
  | h
  | s
  | d
  | q
){
  The size of a vector element: 8, 16, 32, 64, or 128 bits,
  respectively. The sizes are shared with SVE and SME.
}

@doc(
  class VReg(
    number :: Int.in(0, 31),
    size :: ElemSize,
    lanes :: PosInt,
  ):
    implements Operand
){
  A vector register with an @tech{arrangement} of
  @rhombus(lanes) elements of the given @rhombus(size), such
  as @tt{v0.16b}.
}

@doc(
  class VElem(
    number :: Int.in(0, 31),
    size :: ElemSize,
    index :: Nat,
    lanes :: maybe(PosInt) = #false,
  ):
    implements Operand
){
  An element of a vector register, such as @tt{v1.d[1]}, or
  when @rhombus(lanes) is not @rhombus(#false), the
  @rhombus(index)th group of @rhombus(lanes) elements, as of
  the dot-product instructions (such as the @tt{v2.4b[1]} of
  @tt{sdot v0.4s, v1.16b, v2.4b[1]}).
}

@doc(
  class VSegment(number :: Int.in(0, 31), index :: Nat):
    implements Operand
){
  A segment of a vector register that holds the indices of a
  table lookup (@tt{luti2} or @tt{luti4}), such as
  @tt{v2[1]}.
}

@doc(
  class VList(
    first :: Int.in(0, 31),
    count :: Int.in(1, 4),
    size :: ElemSize,
    lanes :: PosInt,
  ):
    implements Operand
  class VListElem(
    first :: Int.in(0, 31),
    count :: Int.in(1, 4),
    size :: ElemSize,
    index :: Nat,
  ):
    implements Operand
){
  A list of @rhombus(count) consecutive vector registers,
  starting with @rhombus(first) and wrapping around from
  @tt{v31} to @tt{v0}, as of the structure loads and stores
  and the table lookups; the registers all have the
  @tech{arrangement} given by @rhombus(lanes) and
  @rhombus(size) (the first form, such as @tt{{v0.16b,
  v1.16b}}), or they all have their @rhombus(index)th
  element of the given @rhombus(size) selected (the second
  form, such as @tt{{v0.s, v1.s}[1]}).
}
