#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/aarch64/operand open
      rhobin/aarch64/register open
      rhobin/aarch64/scalable open
      rhombus open:
        except: Name)

@title(~tag: "aarch64-scalable"){SVE and SME Operands}

@docmodule(~open, rhobin/aarch64/scalable)

@//=============================================================================
@section(~tag: "aarch64-sve"){SVE Operands}

Some SVE instructions treat registers as a whole, such as
unpredicated loads and stores, and bitwise operations. The
element size of a register is therefore optional: where a
@rhombus(size, ~datum) is @rhombus(#false), none is printed.

@doc(
  class ZReg(
    number :: Int.in(0, 31),
    size :: maybe(ElemSize) = #false,
  ):
    implements Operand
){
  A scalable vector register (@tt{z0.s} or @tt{z0}).
}

@doc(
  class ZElem(
    number :: Int.in(0, 31),
    size :: maybe(ElemSize),
    index :: Nat,
  ):
    implements Operand
){
  An element of a scalable vector register (@tt{z1.s[2]}),
  or a 128-bit segment of one (@tt{z0[1]}).
}

@doc(
  class ZList(
    first :: Int.in(0, 31),
    count :: Int.in(1, 4),
    size :: maybe(ElemSize),
    stride :: PosInt = 1,
  ):
    implements Operand
){
  A list of @rhombus(count) scalable vector registers
  (@tt{{z0.s, z1.s}}).

  It starts with @rhombus(first), and each register is
  @rhombus(stride) after the previous one (modulo 32). SME2
  has strided lists, such as @tt{{z0.s, z8.s}}, whose
  @rhombus(stride) is 8.
}

@doc(
  enum PredQualifier
  | z
  | m
){
  What an instruction does with the elements of its result
  for which a governing predicate is inactive: set them to
  zero (@rhombus(#'z)), or leave them unchanged
  (@rhombus(#'m)).
}

@doc(
  class PReg(
    number :: Int.in(0, 15),
    size :: maybe(ElemSize) = #false,
    qualifier :: maybe(PredQualifier) = #false,
  ):
    implements Operand
){
  A predicate register (@tt{p0.b} or @tt{p2}). As a
  governing predicate, it can have a @rhombus(qualifier)
  (@tt{p1/z} or @tt{p2/m}).
}

@doc(
  class PNReg(
    number :: Int.in(0, 15),
    size :: maybe(ElemSize) = #false,
    qualifier :: maybe(PredQualifier) = #false,
  ):
    implements Operand
){
  A predicate-as-counter register (@tt{pn8.b}), which can
  have a @rhombus(qualifier) as a @rhombus(PReg, ~class) can
  (@tt{pn9/z}).
}

@doc(
  class PList(
    first :: Int.in(0, 15),
    count :: Int.in(1, 4),
    size :: maybe(ElemSize),
  ):
    implements Operand
){
  A list of @rhombus(count) consecutive predicate registers
  from @rhombus(first) (@tt{{p0.b, p1.b}}), wrapping around
  from @tt{p15} to @tt{p0}.
}

@doc(
  class PElem(
    reg :: PReg || PNReg,
    index :: Reg,
    offset :: Nat,
  ):
    implements Operand
){
  The element of a predicate register that a general-purpose
  register @rhombus(index) and an immediate @rhombus(offset)
  select, as of @tt{psel} (@tt{p2.s[w12, 1]}).
}

@doc(
  class Indexed(
    base :: Operand,
    index :: Nat,
    ~mul_vl: mul_vl :: Boolean = #false,
  ):
    implements Operand
){
  An operand with an immediate @rhombus(index): @tt{pn8[1]}
  (of @tt{pext}), @tt{zt0[8]}, or @tt{{z15, z16}[0]}.

  If @rhombus(mul_vl) is true, the index is in multiples of
  the vector length (@tt{zt0[2, mul vl]}).
}

@doc(
  class Pattern(code :: Int.in(0, 31)):
    implements Operand
){
  A predicate constraint, as of @tt{ptrue} and the element
  counts (@tt{cntd} and so on).

  It prints by name if it has one (@tt{vl8}, @tt{mul3}, or
  @tt{all}), and otherwise as an immediate (@tt{#14}).
}

@doc(
  class Mul(factor :: PosInt):
    implements Operand
){
  The multiplier of an element count (@tt{mul #4}).
}

@doc(
  class SVEPrefetch(op :: Int.in(0, 15)):
    implements Operand
){
  The operation of an SVE prefetch (@tt{prfb} and so on).

  It prints by name if it has one (@tt{pldl1keep}), and
  otherwise as an immediate (@tt{#6}).
}

@//=============================================================================
@section(~tag: "aarch64-sme"){SME Operands}

@doc(
  enum TileDirection
  | h
  | v
){
  The direction of a slice of a tile: horizontal or
  vertical.
}

@doc(
  class ZA(
    tile :: maybe(Nat) = #false,
    size :: maybe(ElemSize) = #false,
    direction :: maybe(TileDirection) = #false,
  ):
    implements Operand
){
  SME's ZA array, or a part of it, depending on which
  arguments are given:

  @table(
    [@elem{Arguments}, @elem{Operand}, @elem{Example}],
    [@elem{none}, @elem{the whole array}, @tt{za}],
    [@rhombus(size), @elem{the whole array, with an element size}, @tt{za.s}],
    [@elem{@rhombus(tile) and @rhombus(size)}, @elem{a tile}, @tt{za1.s}],
    [@elem{@rhombus(tile), @rhombus(size), and @rhombus(direction)}, @elem{the horizontal or vertical slices of a tile}, @tt{za1h.s}],
  )

  Any other combination is an error, since it cannot be
  written in assembly. So is a @rhombus(tile) that is out of
  range for the @rhombus(size), which determines how many
  tiles there are:

  @table(
    [@elem{Size}, @elem{Tiles}],
    [@rhombus(#'b), @tt{za0}],
    [@rhombus(#'h), @elem{@tt{za0} and @tt{za1}}],
    [@rhombus(#'s), @elem{@tt{za0} to @tt{za3}}],
    [@rhombus(#'d), @elem{@tt{za0} to @tt{za7}}],
    [@rhombus(#'q), @elem{@tt{za0} to @tt{za15}}],
  )
}

@doc(
  class ZASlice(
    array :: ZA,
    index :: Reg,
    offset :: Nat,
    ~count: count :: PosInt = 1,
    ~vg: vg :: maybe(PosInt) = #false,
  ):
    implements Operand
){
  One or more slices of ZA, or of a tile of it
  (@tt{za0h.s[w12, 3]}).

  @itemlist(
    @item{A general-purpose register @rhombus(index) and an
    immediate @rhombus(offset) select the slice.},

    @item{If @rhombus(count) is more than 1, that many
    consecutive offsets from @rhombus(offset) each select
    one (the @tt{0:3} of @tt{za.s[w8, 0:3, vgx4]}).},

    @item{If @rhombus(vg) is not @rhombus(#false), the
    slices are in vector groups of that many (@tt{za.d[w8,
    0, vgx2]}).})
}

@doc(
  class TileList(mask :: Int.in(0, 255)):
    implements Operand
){
  A list of 64-bit tiles of ZA, as of @tt{zero}. Each bit of
  the @rhombus(mask) selects a tile, from @tt{za0.d} for the
  least significant bit to @tt{za7.d} for the most.

  As in LLVM, it prints as @tt{{za}} if all are selected,
  and otherwise as tiles of the largest size that makes up
  the selection exactly (@tt{{za0.h}}, @tt{{za0.s, za2.s}},
  or @tt{{za0.d, za3.d}}).
}

@doc(
  class ZTReg(number :: Int.in(0, 0) = 0):
    implements Operand
){
  SME2's lookup-table register (@tt{zt0}).
}

@doc(
  class Braced(operand :: Operand):
    implements Operand
){
  An @rhombus(operand) in braces, as a list of one element
  (@tt{{za0h.b[w12, 0]}} or @tt{{zt0}}).
}
