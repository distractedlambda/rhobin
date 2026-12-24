#lang rhombus/scribble/manual

@(import:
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
  An address at an immediate @rhombus(offset) (in bytes)
  from @rhombus(base), without writeback, which prints as
  @tt{[x0]} for a zero @rhombus(offset), as @tt{[x0, #0x8]}
  for another number, and as @tt{[x0, :lo12:foo]} for an
  @rhombus(Symbolic, ~class) (from
  @rhombus(symbolize)).
}

@doc(
  class MemPreIndex(base :: Reg, offset :: Int):
    implements Operand
  class MemPostIndex(
    base :: Reg,
    offset :: Int || Reg,
  ):
    implements Operand
){
  An address with writeback: @rhombus(base) plus
  @rhombus(offset), which is the address accessed and then
  the new value of the @rhombus(base) (the pre-indexed form,
  @tt{[sp, #-0x10]!}), or @rhombus(base) itself, after which
  the @rhombus(offset) is added to the @rhombus(base) (the
  post-indexed form, @tt{[x0], #0x10}). A post-indexed
  @rhombus(offset) can be a register (@tt{[x0], x2}), as in
  the structure loads and stores of Advanced SIMD.
}

@doc(
  class MemIndex(
    base :: Reg || ZReg,
    index :: Reg || ZReg,
    modifier :: maybe(Shift || Extend) = #false,
  ):
    implements Operand
){
  An address at a register offset: @rhombus(base) plus
  @rhombus(index), after the @rhombus(modifier) (if any)
  shifts or extends it, such as @tt{[x1, x2]}, @tt{[x1, x2,
  lsl #3]}, or @tt{[x1, w2, sxtw]}. In SVE's vector
  addressing modes, the @rhombus(base) or @rhombus(index)
  (or both) can be a vector, such as @tt{[x0, z1.d, lsl #3]}
  or @tt{[z0.d, z1.d, lsl #2]}.
}

@doc(
  class MemVL(base :: Reg, offset :: Int):
    implements Operand
){
  An address at an @rhombus(offset) in multiples of the
  vector length (or of the predicate length, for a
  predicate) from @rhombus(base), as of SVE's and SME's
  loads and stores, which prints as @tt{[x0, #1, mul vl]},
  or as @tt{[x0]} for a zero @rhombus(offset).
}

@doc(
  class Writeback(
    operand :: Reg || MemOffset,
  ):
    implements Operand
){
  An @rhombus(operand) that an instruction updates, as do
  the memory copy and set instructions (@tt{cpyfp},
  @tt{setp}, ...), which prints with a trailing @tt{!}, such
  as @tt{[x0]!} or @tt{x2!}.
}
