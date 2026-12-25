#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/data_layout open
      rhobin/llvm/decode open
      rhobin/llvm/function_visitor open
      rhobin/llvm/module_visitor open
      rhobin/llvm/operation open
      rhombus open)

@title(~tag: "llvm-instruction-enums"){Operations and Flags}

@docmodule(~open, rhobin/llvm/operation)

These enumerations and data describe the operations of
instructions (see @secref("llvm-instructions")) and of
constant expressions (see @secref("llvm-constants")).

@doc(
  enum BinaryOp
  | add
  | sub
  | mul
  | udiv
  | sdiv
  | urem
  | srem
  | shl
  | lshr
  | ashr
  | and
  | or
  | xor
  | fadd
  | fsub
  | fmul
  | fdiv
  | frem
  enum BinaryFlag
  | nuw
  | nsw
  | exact
  | disjoint
){
  A binary operation of @rhombus(FunctionVisitor.binary) or
  @rhombus(ModuleVisitor.const_binary), where the last five
  are the floating-point operations, and its flags.
}

@doc(
  enum CastOp
  | trunc
  | zext
  | sext
  | fptoui
  | fptosi
  | uitofp
  | sitofp
  | fptrunc
  | fpext
  | ptrtoint
  | inttoptr
  | bitcast
  | addrspacecast
  | ptrtoaddr
  enum CastFlag
  | nuw
  | nsw
  | nneg
){
  A cast operation of @rhombus(FunctionVisitor.cast) or
  @rhombus(ModuleVisitor.const_cast), and its flags.
}

@doc(
  enum FastMathFlag
  | reassoc
  | nnan
  | ninf
  | nsz
  | arcp
  | contract
  | afn
){
  A fast-math flag; the @tt{fast} keyword of textual IR
  stands for all of them.
}

@doc(
  enum GepFlag
  | inbounds
  | nusw
  | nuw
){
  A flag of @rhombus(FunctionVisitor.gep) or
  @rhombus(ModuleVisitor.const_gep). LLVM considers
  @rhombus(#'inbounds) to imply @rhombus(#'nusw), so
  @rhombus(decode) never gives both.
}

@doc(
  enum ICmpPredicate
  | eq
  | ne
  | ugt
  | uge
  | ult
  | ule
  | sgt
  | sge
  | slt
  | sle
  enum FCmpPredicate
  | false
  | oeq
  | ogt
  | oge
  | olt
  | ole
  | one
  | ord
  | uno
  | ueq
  | ugt
  | uge
  | ult
  | ule
  | une
  | true
){
  The predicate of @rhombus(FunctionVisitor.icmp) or
  @rhombus(FunctionVisitor.fcmp), respectively.
}

@doc(
  enum Ordering
  | not_atomic
  | unordered
  | monotonic
  | acquire
  | release
  | acq_rel
  | seq_cst
){
  The ordering of an atomic memory operation, or
  @rhombus(#'not_atomic) for a memory access that is not
  atomic.
}

@doc(
  enum RmwOp
  | xchg
  | add
  | sub
  | and
  | nand
  | or
  | xor
  | max
  | min
  | umax
  | umin
  | fadd
  | fsub
  | fmax
  | fmin
  | uinc_wrap
  | udec_wrap
  | usub_cond
  | usub_sat
  | fmaximum
  | fminimum
  | fmaximumnum
  | fminimumnum
){
  The operation of @rhombus(FunctionVisitor.atomic_rmw).
}

@doc(
  enum TailKind
  | none
  | tail
  | musttail
  | notail
){
  The tail-call marker of a @rhombus(FunctionVisitor.call),
  or @rhombus(#'none) if it has none.
}

@doc(
  class InRange(
    start :: Int,
    end :: Int,
    ~bits: bits :: Int.in(1, 8388608) = 64)
){
  The @tt{inrange(@italic{start}, @italic{end})} of a GEP
  constant expression (see
  @rhombus(ModuleVisitor.const_gep)). The bounds are signed
  integers of @rhombus(bits) bits, which should be the index
  width of the address space of the GEP's base (as the
  module's data layout gives it; see
  @rhombus(DataLayout.index_width)). The constructor fails
  with an error unless the @rhombus(start) is less than the
  @rhombus(end) and both fit that width.

  @margin_note{LLVM itself represents an @tt{inrange} as a
  @tt{ConstantRange}, which can also be empty or wrap
  around; textual IR cannot express such ranges, however,
  and neither can this library.}
}
