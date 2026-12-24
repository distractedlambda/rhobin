#lang rhombus/scribble/manual

@(import:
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

In SVE, the element size of a register is optional, since
some instructions (such as unpredicated loads and stores,
and the bitwise operations) treat registers as a whole;
where an operand takes a @rhombus(maybe(ElemSize), ~annot),
@rhombus(#false) means that no size is printed.

@doc(
  class ZReg(
    number :: Int.in(0, 31),
    size :: maybe(ElemSize) = #false,
  ):
    implements Operand
  class ZElem(
    number :: Int.in(0, 31),
    size :: maybe(ElemSize),
    index :: Nat,
  ):
    implements Operand
){
  A scalable vector register, such as @tt{z0.s} or @tt{z0}
  (the first form), and an element (or a 128-bit segment) of
  one, such as @tt{z1.s[2]} or @tt{z0[1]} (the second form).
}

@doc(
  class PReg(
    number :: Int.in(0, 15),
    size :: maybe(ElemSize) = #false,
    qualifier :: maybe(PredQualifier) = #false,
  ):
    implements Operand
  class PNReg(
    number :: Int.in(0, 15),
    size :: maybe(ElemSize) = #false,
    qualifier :: maybe(PredQualifier) = #false,
  ):
    implements Operand
  enum PredQualifier
  | z
  | m
){
  A predicate register (the first form), such as @tt{p0.b}
  or @tt{p2}, and a predicate-as-counter register (the
  second form), such as @tt{pn8.b}. As a governing
  predicate, either can have a @rhombus(qualifier), which
  says whether the instruction sets its inactive elements to
  zero (@rhombus(#'z), as in @tt{p1/z}) or leaves them
  unchanged (@rhombus(#'m), as in @tt{p2/m}).
}

@doc(
  class ZList(
    first :: Int.in(0, 31),
    count :: Int.in(1, 4),
    size :: maybe(ElemSize),
    stride :: PosInt = 1,
  ):
    implements Operand
  class PList(
    first :: Int.in(0, 15),
    count :: Int.in(1, 4),
    size :: maybe(ElemSize),
  ):
    implements Operand
){
  A list of @rhombus(count) scalable vector registers (the
  first form), starting with @rhombus(first) and each
  @rhombus(stride) registers after the previous one (modulo
  32), such as @tt{{z0.s, z1.s}} or (with a @rhombus(stride)
  of @rhombus(8), as in SME2's strided lists) @tt{{z0.s,
  z8.s}}; and a list of @rhombus(count) consecutive
  predicate registers (the second form), such as @tt{{p0.b,
  p1.b}}.
}

@doc(
  class PElem(
    reg :: PReg || PNReg,
    index :: Reg,
    offset :: Nat,
  ):
    implements Operand
){
  An element of a predicate register that a general-purpose
  register and an immediate @rhombus(offset) select, as of
  @tt{psel}, such as @tt{p2.s[w12, 1]}.
}

@doc(
  class Indexed(
    base :: Operand,
    index :: Nat,
    ~mul_vl: mul_vl :: Boolean = #false,
  ):
    implements Operand
){
  An operand with an immediate @rhombus(index), such as
  @tt{pn8[1]} (of @tt{pext}), @tt{zt0[8]}, or @tt{{z15,
  z16}[0]}, or if @rhombus(mul_vl) is true, with an index in
  multiples of the vector length, such as @tt{zt0[2, mul
  vl]}.
}

@doc(
  class Pattern(code :: Int.in(0, 31)):
    implements Operand
  class Mul(factor :: PosInt):
    implements Operand
){
  A predicate constraint (the first form), as of @tt{ptrue}
  and the element counts (@tt{cntd} and so on), which prints
  by name (such as @tt{vl8}, @tt{mul3}, or @tt{all}) if it
  has one, and otherwise as an immediate (such as @tt{#14});
  and the multiplier of an element count (the second form),
  such as @tt{mul #4}.
}

@doc(
  class SVEPrefetch(op :: Int.in(0, 15)):
    implements Operand
){
  The operation of an SVE prefetch (@tt{prfb} and so on),
  which prints by name (such as @tt{pldl1keep}) if it has
  one, and otherwise as an immediate (such as @tt{#6}).
}

@//=============================================================================
@section(~tag: "aarch64-sme"){SME Operands}

@doc(
  class ZA(
    tile :: maybe(Nat) = #false,
    size :: maybe(ElemSize) = #false,
    direction :: maybe(TileDirection) = #false,
  ):
    implements Operand
  enum TileDirection
  | h
  | v
){
  SME's ZA array as a whole (@tt{za}, or with an element
  @rhombus(size), @tt{za.s}), one of its tiles (@tt{za1.s}),
  or the horizontal or vertical slices of a tile
  (@tt{za1h.s}), as selected by a @rhombus(direction), from
  which a @rhombus(ZASlice, ~class) selects one or more by
  index.

  It is an error for a @rhombus(direction) to be given
  without a @rhombus(tile), for a @rhombus(tile) to be given
  without a @rhombus(size), or for the @rhombus(tile) to be
  out of range for the @rhombus(size) (whose tiles are
  numbered from @rhombus(0) up to @rhombus(0) for
  @rhombus(#'b), @rhombus(1) for @rhombus(#'h), @rhombus(3)
  for @rhombus(#'s), @rhombus(7) for @rhombus(#'d), and
  @rhombus(15) for @rhombus(#'q)), since none of these
  combinations can be written in assembly.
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
  The slices of ZA (or of a tile of it) that a
  general-purpose register @rhombus(index) and an immediate
  @rhombus(offset) select, or that @rhombus(count)
  consecutive offsets from @rhombus(offset) select, in
  vector groups of @rhombus(vg) (if it is not
  @rhombus(#false)), such as @tt{za0h.s[w12, 3]},
  @tt{za.d[w8, 0, vgx2]}, or @tt{za.s[w8, 0:3, vgx4]}.
}

@doc(
  class TileList(mask :: Int.in(0, 255)):
    implements Operand
){
  The 64-bit tiles of ZA that @rhombus(mask) selects (one
  per bit, from @tt{za0.d} in the least significant bit to
  @tt{za7.d} in the most), as of @tt{zero}. It prints as a
  list of tiles of one size, the largest that makes up the
  selection exactly, as LLVM prints it: @tt{{za}} for all of
  them, and otherwise a list such as @tt{{za0.h}},
  @tt{{za0.s, za2.s}}, or @tt{{za0.d, za3.d}}.
}

@doc(
  class ZTReg(number :: Int.in(0, 0) = 0):
    implements Operand
){
  SME2's lookup-table register, @tt{zt0}.
}

@doc(
  class Braced(operand :: Operand):
    implements Operand
){
  An @rhombus(operand) in braces, as a list of one element,
  such as @tt{{za0h.b[w12, 0]}} or @tt{{zt0}}.
}
