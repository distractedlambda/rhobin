#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/aarch64/memory open
      rhobin/aarch64/operand open
      rhobin/aarch64/register open
      rhobin/aarch64/scalable open
      rhobin/aarch64/symbolize open
      rhombus open:
        except: Name)

@title(~tag: "aarch64-memory"){Memory Operands}

@docmodule(~open, rhobin/aarch64/memory)

Each of these classes is for an addressing mode, or a group
of them:

@table(
  [@elem{Class}, @elem{Examples}],
  [@rhombus(MemOffset, ~class), @elem{@tt{[x0]}, @tt{[x0, #0x8]}}],
  [@rhombus(MemPreIndex, ~class), @tt{[sp, #-0x10]!}],
  [@rhombus(MemPostIndex, ~class), @elem{@tt{[x0], #0x10} or @tt{[x0], x2}}],
  [@rhombus(MemIndex, ~class), @elem{@tt{[x1, x2]}, @tt{[x1, w2, sxtw]}}],
  [@rhombus(MemVL, ~class), @tt{[x0, #1, mul vl]}],
  [@rhombus(Writeback, ~class), @tt{[x0]!}],
)

The base of an address is a 64-bit general-purpose register
(a @rhombus(Reg, ~class) whose @rhombus(Reg.kind) is
@rhombus(#'x) or @rhombus(#'sp)) or, for SVE's vector
addressing modes, a @rhombus(ZReg, ~class).

@doc(
  class MemOffset(
    base :: Reg || ZReg,
    offset :: Int || Symbolic = 0,
  ):
    implements Operand
){
  The address at an @rhombus(offset) in bytes from the
  @rhombus(base), without writeback.

  It prints as @tt{[x0]} for a zero @rhombus(offset), as
  @tt{[x0, #0x8]} for another number, and as @tt{[x0,
  :lo12:foo]} for a @rhombus(Symbolic, ~class) (from
  @rhombus(symbolize)).
}

@doc(
  class MemPreIndex(base :: Reg, offset :: Int):
    implements Operand
){
  The pre-indexed address @rhombus(base) plus
  @rhombus(offset), which is also the new value of the
  @rhombus(base) (@tt{[sp, #-0x10]!}).
}

@doc(
  class MemPostIndex(
    base :: Reg,
    offset :: Int || Reg,
  ):
    implements Operand
){
  The post-indexed address @rhombus(base), to which the
  @rhombus(offset) is added afterward (@tt{[x0], #0x10}).

  The @rhombus(offset) can be a register (@tt{[x0], x2}), as
  in the structure loads and stores of Advanced SIMD.
}

@doc(
  class MemIndex(
    base :: Reg || ZReg,
    index :: Reg || ZReg,
    modifier :: maybe(Shift || Extend) = #false,
  ):
    implements Operand
){
  The address @rhombus(base) plus @rhombus(index) (@tt{[x1,
  x2]}). The @rhombus(modifier), if any, shifts or extends
  the @rhombus(index) first (@tt{[x1, x2, lsl #3]} or
  @tt{[x1, w2, sxtw]}).

  In SVE's vector addressing modes, either or both of
  @rhombus(base) and @rhombus(index) are vectors (@tt{[x0,
  z1.d, lsl #3]} or @tt{[z0.d, z1.d, lsl #2]}).
}

@doc(
  class MemVL(base :: Reg, offset :: Int):
    implements Operand
){
  The address at an @rhombus(offset) from the @rhombus(base)
  in multiples of the vector length, as of SVE's and SME's
  loads and stores (@tt{[x0, #1, mul vl]}). For a load or
  store of a predicate, it is in multiples of the predicate
  length.

  It prints as @tt{[x0]} for a zero @rhombus(offset).
}

@doc(
  class Writeback(
    operand :: Reg || MemOffset,
  ):
    implements Operand
){
  An @rhombus(operand) that an instruction updates
  (@tt{[x0]!} or @tt{x2!}), as do the memory copy and set
  instructions (@tt{cpyfp}, @tt{setp}, ...).
}
