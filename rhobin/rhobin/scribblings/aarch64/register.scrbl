#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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

@//=============================================================================
@section(~tag: "aarch64-scalar-registers"){General-Purpose and Scalar Registers}

@doc(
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
  A kind of register, or of view of one:

  @table(
    [@elem{Kind}, @elem{Registers}],
    [@rhombus(#'x), @elem{the 64-bit general-purpose registers, including @tt{xzr}}],
    [@rhombus(#'w), @elem{their 32-bit views, including @tt{wzr}}],
    [@rhombus(#'sp), @elem{the stack pointer}],
    [@rhombus(#'wsp), @elem{its 32-bit view}],
    [@elem{@rhombus(#'b), @rhombus(#'h), @rhombus(#'s), @rhombus(#'d), @rhombus(#'q)}, @elem{the 8-bit, 16-bit, 32-bit, 64-bit, and 128-bit scalar views of the FP/SIMD registers}],
  )
}

@doc(
  class Reg(kind :: RegKind, number :: Int.in(0, 31)):
    implements Operand
){
  A general-purpose register (@tt{x0}, @tt{wzr}, or
  @tt{sp}), or a scalar view of an FP/SIMD register
  (@tt{d0}).

  The general-purpose register with @rhombus(number) 31 is
  the zero register if its @rhombus(kind) is @rhombus(#'x)
  or @rhombus(#'w), and the stack pointer if it is
  @rhombus(#'sp) or @rhombus(#'wsp). A stack pointer must
  have that number.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      Reg(#'x, 31).to_string()
      Reg(#'sp, 31).to_string()
      Reg(#'q, 7).to_string()
  )
}

@doc(
  property (reg :: Reg).is_gpr :: Boolean
){
  Whether the register is a general-purpose one, including
  the zero register and the stack pointer.
}

@doc(
  property (reg :: Reg).is_x :: Boolean
){
  Whether the register is a 64-bit general-purpose one,
  including @tt{xzr} and @tt{sp}.
}

@doc(
  property (reg :: Reg).is_zr :: Boolean
){
  Whether the register is the zero register (@tt{xzr} or
  @tt{wzr}).
}

@doc(
  property (reg :: Reg).is_sp :: Boolean
){
  Whether the register is the stack pointer (@tt{sp} or
  @tt{wsp}).
}

@//=============================================================================
@section(~tag: "aarch64-simd"){Vector Registers}

An Advanced SIMD vector register is described by its number,
the size of its elements, and the number of elements. The
latter two make up its @deftech{arrangement}, such as
@tt{16b} (16 elements of 8 bits) or @tt{2d}.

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
  The size of a vector's elements, which SVE and SME share:

  @table(
    [@elem{Size}, @elem{Bits}],
    [@rhombus(#'b), "8"],
    [@rhombus(#'h), "16"],
    [@rhombus(#'s), "32"],
    [@rhombus(#'d), "64"],
    [@rhombus(#'q), "128"],
  )
}

@doc(
  class VReg(
    number :: Int.in(0, 31),
    size :: ElemSize,
    lanes :: PosInt,
  ):
    implements Operand
){
  A vector register (@tt{v0.16b}), with an
  @tech{arrangement} of @rhombus(lanes) elements of the
  @rhombus(size).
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
  An element of a vector register (@tt{v1.d[1]}).

  If @rhombus(lanes) is not @rhombus(#false), it is instead
  a group of that many elements, as of the dot-product
  instructions (the @tt{v2.4b[1]} of @tt{sdot v0.4s, v1.16b,
  v2.4b[1]}). The @rhombus(index) then counts groups.
}

@doc(
  class VSegment(number :: Int.in(0, 31), index :: Nat):
    implements Operand
){
  A segment of a vector register (@tt{v2[1]}), which holds
  the indices of a table lookup by @tt{luti2} or @tt{luti4}.
}

@doc(
  class VList(
    first :: Int.in(0, 31),
    count :: Int.in(1, 4),
    size :: ElemSize,
    lanes :: PosInt,
  ):
    implements Operand
){
  A list of vector registers (@tt{{v0.16b, v1.16b}}), as of
  the structure loads and stores and the table lookups.

  It has @rhombus(count) consecutive registers from
  @rhombus(first), wrapping around from @tt{v31} to @tt{v0}.
  They all have the @tech{arrangement} of @rhombus(lanes)
  elements of the @rhombus(size).
}

@doc(
  class VListElem(
    first :: Int.in(0, 31),
    count :: Int.in(1, 4),
    size :: ElemSize,
    index :: Nat,
  ):
    implements Operand
){
  The element at the @rhombus(index) in each register of a
  list (@tt{{v0.s, v1.s}[1]}). The registers are as for
  @rhombus(VList, ~class).
}
