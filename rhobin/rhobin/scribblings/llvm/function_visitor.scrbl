#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/attribute open
      rhobin/llvm/builder open
      rhobin/llvm/debug_info open
      rhobin/llvm/function_visitor open
      rhobin/llvm/global open
      rhobin/llvm/handle open
      rhobin/llvm/module_visitor open
      rhobin/llvm/operation open
      rhobin/llvm/type open
      rhombus open:
        except: Block)

@title(~tag: "llvm-instructions"){Function Visitors}

@docmodule(~open, rhobin/llvm/function_visitor)

@doc(
  class FunctionVisitor():
    nonfinal
  method (fv :: FunctionVisitor).finish()
){
  A @tech{visitor} for the body of a function (see
  @rhombus(ModuleVisitor.define)), whose methods this
  section describes. Each does nothing and returns
  @rhombus(#false) by default, except that
  @rhombus(FunctionVisitor.finish), which visits the end of
  the body, returns @rhombus(#void).

  As for @rhombus(ModuleVisitor, ~class), the annotations
  shown are those that the builders and text printer
  require, and the errors described are the builders'.

  A method for an instruction visits an instruction at the
  insertion point, and its result stands for that of the
  instruction. In a builder or text printer, it returns the
  instruction's result as a @rhombus(Value, ~annot), or
  @rhombus(#false) if there is none; an instruction has no
  result if its type would be @rhombus(#'void), as for a
  store or for a call of a function that returns
  @rhombus(#'void). Every such method accepts the following
  arguments besides those shown below:
  @itemlist(
    @item{@rhombus(~metadata), which is a map from the kinds
    of the instruction's metadata attachments (as for
    @rhombus(ModuleVisitor.attach_metadata)) to nodes,
    @rhombus({}) by default. An instruction has at most one
    attachment of each kind. Its debug location is not an
    attachment in bitcode; LLVM's reader accepts a
    @rhombus("dbg") attachment as one, however, and so does
    a builder, but only for an instruction without a debug
    location (see @rhombus(FunctionVisitor.set_debug_loc));
    and},

    @item{if the instruction can have a result,
    @rhombus(~name), which is the result's name (a byte
    string or string), or @rhombus(#false) by default. An
    instruction without a result cannot have a name.})
}

@//=============================================================================
@section(~tag: "llvm-blocks"){Parameters and Blocks}

@doc(
  method (fv :: FunctionVisitor).param(index :: Nat)
){
  Returns what stands for the parameter at the
  @rhombus(index) (from 0) as an operand.
}

@doc(
  method (fv :: FunctionVisitor).block(
    name :: maybe(Bytes || ReadableString) = #false
  )
  method (fv :: FunctionVisitor).position_at_end(
    block :: Block
  )
){
  The @rhombus(FunctionVisitor.block) method adds an empty
  basic block to the end of the function (whose first block
  is its entry block), and
  @rhombus(FunctionVisitor.position_at_end) sets the
  insertion point to the end of the @rhombus(block), so that
  the instructions visited next belong to it.

  Every block must have at least one instruction, the last
  of which must be a @tech{terminator}, which no other
  instruction of the block can be.
}

@doc(
  method (fv :: FunctionVisitor).forward(type :: Type)
  method (fv :: FunctionVisitor).resolve(
    forward :: Value,
    value :: Value
  )
){
  Returns a @tech{forward reference} to a value of the
  @rhombus(type) that is visited later, or resolves one,
  respectively; the @rhombus(forward) then stands for the
  @rhombus(value), which must be of that type. A forward
  reference can be resolved only once.
}

@//=============================================================================
@section(~tag: "llvm-terminators"){Terminators}

A @deftech{terminator} ends a block.

@doc(
  method (fv :: FunctionVisitor).ret(value :: Value)
  method (fv :: FunctionVisitor).ret_void()
  method (fv :: FunctionVisitor).unreachable()
){
  Visits a return from the function, with the
  @rhombus(value) as its result (@tt{ret}) or without one
  (@tt{ret void}); or a marker of a point that execution
  never reaches (@tt{unreachable}), respectively.
}

@doc(
  method (fv :: FunctionVisitor).br(dest :: Block)
  method (fv :: FunctionVisitor).cond_br(
    cond :: Value,
    then :: Block,
    else :: Block
  )
){
  Visits an unconditional branch to the block
  @rhombus(dest), or a conditional branch to @rhombus(then)
  or @rhombus(else) according to the @rhombus(cond), which
  must be of type @rhombus(i1), respectively.
}

@doc(
  method (fv :: FunctionVisitor).switch(
    value :: Value,
    default :: Block,
    cases :: List.of([Value, Block]) = []
  )
){
  Visits a multiway branch. Each of the @rhombus(cases) is a
  list of an integer @tech{constant} and the block to which
  the @rhombus(value) branches if it is equal to that
  constant; a value that is equal to none of them branches
  to the @rhombus(default) block. The @rhombus(value) must
  be an integer, and each case's constant must be of the
  same type.
}

@doc(
  method (fv :: FunctionVisitor).indirect_br(
    address :: Value,
    dests :: List.of(Block)
  )
){
  Visits an indirect branch to the block at the
  @rhombus(address) (which must be a pointer), which must be
  one of the @rhombus(dests).
}

@doc(
  method (fv :: FunctionVisitor).invoke(
    type :: Type.Function,
    callee :: Value,
    args :: List.of(Value),
    normal :: Block,
    unwind :: Block,
    ~cc: cc :: CallingConv = #'ccc,
    ~attributes: attributes :: AttributeList = AttributeList(),
    ~bundles: bundles :: List.of([Bytes || ReadableString, List.of(Value)]) = []
  )
  method (fv :: FunctionVisitor).resume(value :: Value)
){
  Visits a call that can unwind, which is as for
  @rhombus(FunctionVisitor.call), but which then branches to
  the block @rhombus(normal) if the call returns, or to the
  block @rhombus(unwind) (which must start with a landing
  pad, or, for funclet-based exception handling, a
  catchswitch or cleanup pad) if it unwinds; or the
  resumption of an exception's propagation, which the
  @rhombus(value) describes (as produced by a landing pad),
  respectively.
}

@doc(
  method (fv :: FunctionVisitor).call_br(
    type :: Type.Function,
    callee :: Value,
    args :: List.of(Value),
    default :: Block,
    indirect :: List.of(Block) = [],
    ~cc: cc :: CallingConv = #'ccc,
    ~attributes: attributes :: AttributeList = AttributeList(),
    ~bundles: bundles :: List.of([Bytes || ReadableString, List.of(Value)]) = []
  )
){
  Visits a call that can branch elsewhere than to the
  following code (@tt{callbr}), which is as for
  @rhombus(FunctionVisitor.call), but which then branches to
  the block @rhombus(default), or else to one of the
  @rhombus(indirect) blocks. This corresponds to GNU C's
  @tt{asm goto}: the @rhombus(callee) is then inline
  assembly, whose constraints refer to the
  @rhombus(indirect) blocks with label constraints
  (@tt{!i}), in order. LLVM also allows a few intrinsics as
  the callee, which its verifier checks.
}

@//=============================================================================
@section(~tag: "llvm-operations"){Operations}

@doc(
  method (fv :: FunctionVisitor).binary(
    op :: BinaryOp,
    lhs :: Value,
    rhs :: Value,
    ~flags: flags :: Set.of(BinaryFlag) = Set{},
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{}
  )
  method (fv :: FunctionVisitor).fneg(
    value :: Value,
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{}
  )
){
  Visits a binary operation, or a floating-point negation,
  whose result has the type of its operands. The operands of
  a binary operation must have the same type, which must be
  floating-point (or a vector of floating-point numbers) if
  the @rhombus(op) is a floating-point operation, and an
  integer (or a vector of integers) otherwise; the operand
  of a negation must be floating-point.

  The flags @rhombus(#'nuw) and @rhombus(#'nsw) are allowed
  only on @rhombus(#'add), @rhombus(#'sub), @rhombus(#'mul),
  and @rhombus(#'shl); @rhombus(#'exact) only on
  @rhombus(#'udiv), @rhombus(#'sdiv), @rhombus(#'lshr), and
  @rhombus(#'ashr); @rhombus(#'disjoint) only on
  @rhombus(#'or); and fast-math flags only on floating-point
  operations.
}

@doc(
  method (fv :: FunctionVisitor).cast(
    op :: CastOp,
    value :: Value,
    type :: Type,
    ~flags: flags :: Set.of(CastFlag) = Set{},
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{}
  )
){
  Visits a conversion of the @rhombus(value) to the
  @rhombus(type), which is the type of the result.

  The @rhombus(op) must be able to convert between the types
  (unlike a @rhombus(#'zext) to a narrower type, for
  instance). The flags @rhombus(#'nuw) and @rhombus(#'nsw)
  are allowed only on @rhombus(#'trunc), @rhombus(#'nneg)
  only on @rhombus(#'zext) and @rhombus(#'uitofp), and
  fast-math flags only on @rhombus(#'uitofp),
  @rhombus(#'sitofp), @rhombus(#'fptrunc), and
  @rhombus(#'fpext).
}

@doc(
  method (fv :: FunctionVisitor).icmp(
    pred :: ICmpPredicate,
    lhs :: Value,
    rhs :: Value,
    ~samesign: samesign :: Boolean = #false
  )
  method (fv :: FunctionVisitor).fcmp(
    pred :: FCmpPredicate,
    lhs :: Value,
    rhs :: Value,
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{}
  )
){
  Visits a comparison of integers (or pointers) or of
  floating-point numbers, respectively, by the predicate
  @rhombus(pred). The operands must have the same type,
  which must be an integer or pointer (or a vector of them)
  for the former, and floating-point (or a vector) for the
  latter. The result is a @rhombus(i1), or a vector of them
  if the operands are vectors.
}

@doc(
  method (fv :: FunctionVisitor).select(
    cond :: Value,
    then :: Value,
    else :: Value,
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{}
  )
){
  Visits a choice between the values @rhombus(then) and
  @rhombus(else) according to the @rhombus(cond), which must
  be a @rhombus(i1) (or a vector of them, to choose
  elementwise). The @rhombus(then) and @rhombus(else) must
  have the same type, which is the type of the result.

  Fast-math flags are allowed only on a select whose type is
  floating-point, as LLVM's @tt{FPMathOperator} defines it
  (i.e., a floating-point type, a vector of one, a possibly
  nested array of either, or an unnamed struct whose
  elements are all of the same such scalar or vector type).
  The same applies to the fast-math flags of a phi or call.
}

@doc(
  method (fv :: FunctionVisitor).phi(
    type :: Type,
    incoming :: List.of([Value, Block]) = [],
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{}
  )
){
  Visits a choice among the @rhombus(incoming) values. Each
  is given as a list of the value, which must be of the
  @rhombus(type), and the predecessor block from which
  control arrives when it is chosen. The result is of the
  @rhombus(type). A builder can also add incoming values
  later, with @rhombus(FunctionBuilder.add_incoming).
}

@doc(
  method (fv :: FunctionVisitor).freeze(value :: Value)
){
  Visits a use of the @rhombus(value), or else of an
  arbitrary but fixed value of its type if the
  @rhombus(value) is @tt{undef} or @tt{poison}
  (@tt{freeze}).
}

@//=============================================================================
@section(~tag: "llvm-memory"){Memory}

@doc(
  method (fv :: FunctionVisitor).alloca(
    type :: Type,
    ~count: count :: maybe(Value) = #false,
    ~align: align :: maybe(Alignment) = #false,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~inalloca: inalloca :: Boolean = #false,
    ~swifterror: swifterror :: Boolean = #false
  )
){
  Visits an allocation of space on the stack for
  @rhombus(count) values of the @rhombus(type) (or for one,
  if the @rhombus(count) is @rhombus(#false)), which
  produces a pointer in the @rhombus(addrspace). The
  @rhombus(count) must be an integer. Without an
  @rhombus(align)ment, which then defaults to that of the
  @rhombus(type), the type must have a size (i.e., it cannot
  be or contain an opaque struct, for instance).
}

@doc(
  method (fv :: FunctionVisitor).load(
    type :: Type,
    ptr :: Value,
    ~align: align :: maybe(Alignment) = #false,
    ~volatile: volatile :: Boolean = #false,
    ~ordering: ordering :: Ordering = #'not_atomic,
    ~syncscope: syncscope :: String = ""
  )
  method (fv :: FunctionVisitor).store(
    value :: Value,
    ptr :: Value,
    ~align: align :: maybe(Alignment) = #false,
    ~volatile: volatile :: Boolean = #false,
    ~ordering: ordering :: Ordering = #'not_atomic,
    ~syncscope: syncscope :: String = ""
  )
){
  Visits a load of a value of the @rhombus(type) from the
  address @rhombus(ptr), or a store of the @rhombus(value)
  there, respectively; the @rhombus(ptr) must be a pointer.
  The access is atomic iff the @rhombus(ordering) is not
  @rhombus(#'not_atomic), and the @rhombus(syncscope) names
  its synchronization scope, where @rhombus("") is the
  system scope (the default in textual IR) and
  @rhombus("singlethread") is the single-thread scope.

  The type of the value that is loaded or stored cannot be
  @rhombus(#'void), @rhombus(#'label), @rhombus(#'metadata),
  @rhombus(#'token), @rhombus(#'x86_amx), or a function
  type, and it must have a size unless there is an
  @rhombus(align)ment, as for
  @rhombus(FunctionVisitor.alloca). An atomic access must
  have an @rhombus(align)ment, and its @rhombus(ordering)
  cannot be @rhombus(#'release) or @rhombus(#'acq_rel) for a
  load, nor @rhombus(#'acquire) or @rhombus(#'acq_rel) for a
  store; a non-atomic access must have the
  @rhombus(syncscope) @rhombus("").
}

@doc(
  method (fv :: FunctionVisitor).fence(
    ordering :: Ordering,
    ~syncscope: syncscope :: String = ""
  )
){
  Visits a memory fence, whose @rhombus(ordering) must be
  @rhombus(#'acquire), @rhombus(#'release),
  @rhombus(#'acq_rel), or @rhombus(#'seq_cst), and whose
  @rhombus(syncscope) is as for
  @rhombus(FunctionVisitor.load).
}

@doc(
  method (fv :: FunctionVisitor).cmpxchg(
    ptr :: Value,
    cmp :: Value,
    new :: Value,
    success :: Ordering,
    failure :: Ordering,
    ~weak: weak :: Boolean = #false,
    ~volatile: volatile :: Boolean = #false,
    ~syncscope: syncscope :: String = "",
    ~align: align :: maybe(Alignment) = #false
  )
){
  Visits an atomic compare-and-exchange, which compares the
  value at the address @rhombus(ptr) to @rhombus(cmp) and
  replaces it with @rhombus(new) if they are equal, where
  @rhombus(new) must be of the type of @rhombus(cmp). The
  result is a literal struct of the loaded value and a
  @rhombus(i1) that indicates success (i.e., of type @tt{{
  @italic{T}, i1 }}).

  Neither ordering can be @rhombus(#'not_atomic) or
  @rhombus(#'unordered), and the @rhombus(failure) ordering
  cannot be @rhombus(#'release) or @rhombus(#'acq_rel),
  either.
}

@doc(
  method (fv :: FunctionVisitor).atomic_rmw(
    op :: RmwOp,
    ptr :: Value,
    value :: Value,
    ordering :: Ordering,
    ~volatile: volatile :: Boolean = #false,
    ~syncscope: syncscope :: String = "",
    ~align: align :: maybe(Alignment) = #false,
    ~elementwise: elementwise :: Boolean = #false
  )
){
  Visits an atomic read-modify-write, which replaces the
  value at the address @rhombus(ptr) with the result of the
  @rhombus(op) on it and the @rhombus(value), and which
  produces the original value (of the type of
  @rhombus(value)). The @rhombus(elementwise) flag
  (@tt{elementwise} in textual IR) makes an operation on a
  vector atomic only for each element. The
  @rhombus(ordering) cannot be @rhombus(#'not_atomic) or
  @rhombus(#'unordered).
}

@doc(
  method (fv :: FunctionVisitor).gep(
    source_type :: Type,
    base :: Value,
    indices :: List.of(Value),
    ~flags: flags :: Set.of(GepFlag) = Set{}
  )
){
  Visits an address computation (@tt{getelementptr}) from
  the @rhombus(base) pointer, by the @rhombus(indices) into
  the @rhombus(source_type). The result is a pointer in the
  address space of the @rhombus(base), or a vector of such
  pointers if the @rhombus(base) or any index is a vector.

  The @rhombus(indices) must be integers (or vectors of
  them), and those after the first must lead to an element
  of the @rhombus(source_type), where an index into a struct
  must be a constant @tt{i32} (or a vector of equal ones)
  that is less than the number of its elements.
}

@//=============================================================================
@section(~tag: "llvm-calls"){Calls and Exceptions}

@doc(
  method (fv :: FunctionVisitor).call(
    type :: Type.Function,
    callee :: Value,
    args :: List.of(Value),
    ~cc: cc :: CallingConv = #'ccc,
    ~attributes: attributes :: AttributeList = AttributeList(),
    ~tail: tail :: TailKind = #'none,
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{},
    ~bundles: bundles :: List.of([Bytes || ReadableString, List.of(Value)]) = []
  )
){
  Visits a call of the @rhombus(callee), which must be a
  pointer (or the result of
  @rhombus(ModuleVisitor.inline_asm)), as a function of the
  @rhombus(type), with the @rhombus(args); the result has
  the @rhombus(type)'s result type. There must be exactly
  one argument for each parameter of the @rhombus(type), or
  at least as many arguments as parameters if the
  @rhombus(type) is variadic; each argument must be of the
  corresponding parameter's type, and an argument for a
  parameter of type @rhombus(#'metadata) must be the result
  of @rhombus(FunctionVisitor.metadata_value). The
  @rhombus(cc) is the calling convention, the
  @rhombus(attributes) are those of the call site, and the
  @rhombus(tail) is the call's tail-call marker (if any).
  The @rhombus(fast_math) flags are allowed only for a
  floating-point result type, as described for
  @rhombus(FunctionVisitor.select).

  Each of the @rhombus(bundles) is an operand bundle (as in
  @tt{[ "deopt"(i32 1) ]}), given as a list of its tag and a
  list of its inputs, which can include metadata. A call or
  invoke within a funclet (see @secref("llvm-funclets")) has
  a @rhombus(#"funclet") bundle, whose input is the
  funclet's pad.

  @margin_note{Metadata as a variadic argument is best
  avoided: LLVM writes it as if it were a value, in a way
  that its reader can tell apart only by comparing the
  metadata's ID to the call's. A module builder fails to
  finish a module in which LLVM would read such an argument
  as a value instead.}
}

@doc(
  method (fv :: FunctionVisitor).metadata_value(metadata)
){
  Visits metadata as an operand (@tt{metadata ...} in
  textual IR), which is a string, a node, a @tech{constant},
  or @deftech{function-local metadata}: a parameter or the
  result of an instruction (as in @tt{metadata i32 %x}), or
  the result of @rhombus(FunctionVisitor.di_arg_list). It
  can only be an argument of a call, as is common for
  intrinsics, or an input of an operand bundle.
}

@doc(
  method (fv :: FunctionVisitor).va_arg(
    type :: Type,
    list :: Value
  )
){
  Visits a retrieval of the next variadic argument, of the
  @rhombus(type), from the @tt{va_list} at the
  @rhombus(list).
}

@doc(
  method (fv :: FunctionVisitor).landing_pad(
    type :: Type,
    clauses :: List.of([matching(#'catch || #'filter), Value]) = [],
    ~cleanup: cleanup :: Boolean = #false
  )
){
  Visits the landing pad at the start of a block to which a
  @rhombus(FunctionVisitor.invoke) unwinds, which produces a
  value of the @rhombus(type) that describes the exception.
  Each of the @rhombus(clauses) is a list of its kind, which
  is that of a @tt{catch} or @tt{filter} clause in textual
  IR, and its value; and @rhombus(cleanup) corresponds to
  the @tt{cleanup} keyword.
}

@//=============================================================================
@section(~tag: "llvm-funclets"){Funclet-Based Exception Handling}

The instructions in this section implement exception
handling with @deftech{funclets}, as on Windows (with the
personalities @tt{__CxxFrameHandler3} and
@tt{__C_specific_handler}, for example), in contrast to the
landing pads of other platforms: each handler and cleanup is
a region of a function that starts with a pad, which the
personality may run as a function of its own. A pad produces
a value of type @rhombus(#'token), which instructions in the
funclet refer to: the catchret or cleanupret that leaves it,
a nested pad or catchswitch (as its @rhombus(parent)), and
the @rhombus(#"funclet") operand bundles of calls and
invokes within it.

The @rhombus(parent) of an instruction that is not within a
funclet is @tt{none}; that is, the result of
@rhombus(ModuleVisitor.null) for the type @rhombus(#'token).
An @rhombus(unwind) of @rhombus(#false) corresponds to
@tt{unwind to caller}. A @rhombus(parent) or @rhombus(pad)
must be of type @rhombus(#'token); LLVM's verifier checks
the rest (that each refers to the right kind of instruction,
for instance).

@doc(
  method (fv :: FunctionVisitor).catch_switch(
    parent :: Value,
    handlers :: List.of(Block),
    ~unwind: unwind :: maybe(Block) = #false
  )
){
  Visits a @tech{terminator} that dispatches an exception to
  one of the @rhombus(handlers) (each a block that starts
  with a catch pad), or else unwinds to the block
  @rhombus(unwind) (or to the caller), which produces a
  @rhombus(#'token) for the handlers' pads to refer to. This
  corresponds to @tt{catchswitch within @italic{parent}
  [label @italic{handler}, ...] unwind @italic{...}} in
  textual IR.
}

@doc(
  method (fv :: FunctionVisitor).catch_pad(
    parent :: Value,
    args :: List.of(Value) = []
  )
  method (fv :: FunctionVisitor).cleanup_pad(
    parent :: Value,
    args :: List.of(Value) = []
  )
){
  Visits the pad at the start of a handler's funclet or of a
  cleanup's funclet, respectively, which produces a
  @rhombus(#'token). The @rhombus(parent) of a catch pad is
  its catchswitch, and that of a cleanup pad is the
  enclosing pad (or @tt{none}); the @rhombus(args) are for
  the personality, which interprets them (e.g., as a type
  descriptor, flags, and the address of the exception
  object's variable, for @tt{__CxxFrameHandler3}).
}

@doc(
  method (fv :: FunctionVisitor).catch_ret(
    pad :: Value,
    dest :: Block
  )
  method (fv :: FunctionVisitor).cleanup_ret(
    pad :: Value,
    ~unwind: unwind :: maybe(Block) = #false
  )
){
  Visits a @tech{terminator} that leaves the funclet of a
  catch pad (its @rhombus(pad)) for the block
  @rhombus(dest), which ends the handling of the exception
  (@tt{catchret from @italic{pad} to label @italic{dest}});
  or that leaves the funclet of a cleanup pad, which
  continues the exception's propagation by unwinding to the
  block @rhombus(unwind) (or to the caller), respectively.
}

@//=============================================================================
@section(~tag: "llvm-aggregates"){Aggregates and Vectors}

@doc(
  method (fv :: FunctionVisitor).extract_value(
    agg :: Value,
    indices :: List.of(Nat)
  )
  method (fv :: FunctionVisitor).insert_value(
    agg :: Value,
    value :: Value,
    indices :: List.of(Nat)
  )
){
  Visits an extraction of the element of the struct or array
  @rhombus(agg) at the path @rhombus(indices), or a copy of
  @rhombus(agg) in which that element is replaced by the
  @rhombus(value), respectively. The @rhombus(indices) must
  be nonempty and valid for the type of @rhombus(agg) (where
  no element along the path can be a vector), and the
  @rhombus(value) must have the type of the element.
}

@doc(
  method (fv :: FunctionVisitor).extract_element(
    vec :: Value,
    index :: Value
  )
  method (fv :: FunctionVisitor).insert_element(
    vec :: Value,
    value :: Value,
    index :: Value
  )
){
  Visits an extraction of the element of the vector
  @rhombus(vec) at the @rhombus(index), or a copy of
  @rhombus(vec) in which that element is replaced by the
  @rhombus(value) (which must be of the vector's element
  type), respectively. The @rhombus(index) must be an
  integer (of any width).
}

@doc(
  method (fv :: FunctionVisitor).shuffle_vector(
    v1 :: Value,
    v2 :: Value,
    mask :: List.of(maybe(Nat))
  )
){
  Visits a vector of the elements of the vectors
  @rhombus(v1) and @rhombus(v2) (which must be of the same
  type) chosen by the @rhombus(mask), whose elements are
  indices into their concatenation, or @rhombus(#false) for
  @tt{poison}. The result has the element type of
  @rhombus(v1), the length of the @rhombus(mask), and is
  scalable iff @rhombus(v1) is.

  The @rhombus(mask) must be nonempty, and its elements less
  than 2@superscript{31}; moreover, if @rhombus(v1) is
  scalable, its elements must be all @rhombus(0) or all
  @rhombus(#false), since only those masks can be written
  for scalable vectors. (Decoding fails with an error for a
  mask that is a splat of more than 2@superscript{20}
  elements.)
}

@//=============================================================================
@section(~tag: "llvm-debug"){Debug Locations and Records}

An instruction can have a debug location, and debug records
that precede it, which are the form of debug information
about variables that LLVM uses instead of calls to
intrinsics such as @tt{llvm.dbg.value}. Both refer to the
nodes of debug information (see @secref("llvm-debug-info"));
that these are of the right kinds is left to LLVM's
verifier.

@doc(
  method (fv :: FunctionVisitor).set_debug_loc(
    line :: Int.in(0, 0xFFFFFFFF),
    column :: Int.in(0, 0xFFFF),
    scope :: Metadata,
    ~inlined_at: inlined_at :: maybe(Metadata) = #false,
    ~implicit_code: implicit_code :: Boolean = #false,
    ~atom_group: atom_group :: Int.in(0, 0x1FFFFFFFFFFFFFFF) = 0,
    ~atom_rank: atom_rank :: Int.in(0, 7) = 0
  )
  method (fv :: FunctionVisitor).clear_debug_loc()
){
  Sets the debug location of the instructions that are
  visited from then on (as in @tt{!dbg !DILocation(...)}),
  until it is set again or cleared, much as
  @tt{SetCurrentDebugLocation} does for LLVM's
  @tt{IRBuilder}. The arguments are as for
  @rhombus(DebugInfoVisitor.di_location), and are limited to
  the sizes in which LLVM keeps them.

  Bitcode writes the location of an instruction as the
  fields of a record, rather than as a node, and LLVM's
  reader makes a uniqued @tt{DILocation} of them; whether it
  was a distinct one is therefore not preserved (even by
  LLVM).
}

@doc(
  method (fv :: FunctionVisitor).dbg_value(
    value,
    variable :: Metadata,
    expression :: Metadata,
    location :: Metadata
  )
  method (fv :: FunctionVisitor).dbg_declare(
    value,
    variable :: Metadata,
    expression :: Metadata,
    location :: Metadata
  )
  method (fv :: FunctionVisitor).dbg_declare_value(
    value,
    variable :: Metadata,
    expression :: Metadata,
    location :: Metadata
  )
  method (fv :: FunctionVisitor).dbg_assign(
    value,
    variable :: Metadata,
    expression :: Metadata,
    assign_id :: Metadata,
    address,
    address_expression :: Metadata,
    location :: Metadata
  )
  method (fv :: FunctionVisitor).dbg_label(
    label :: Metadata,
    location :: Metadata
  )
){
  Visits a @deftech{debug record}, which describes a source
  variable or label at the point of the instruction that is
  visited next. The methods correspond to @tt{#dbg_value},
  @tt{#dbg_declare}, @tt{#dbg_declare_value},
  @tt{#dbg_assign}, and @tt{#dbg_label} in textual IR,
  respectively, with their operands in the same order. The
  @rhombus(value) and @rhombus(address) are values or
  metadata, as for @rhombus(FunctionVisitor.metadata_value)
  (typically a parameter, the result of an instruction, a
  @tech{constant}, or a list from
  @rhombus(FunctionVisitor.di_arg_list)), and the others are
  nodes: a @tt{DILocalVariable}, @tt{DIExpression}s, a
  @tt{DIAssignID}, a @tt{DILabel}, and a @tt{DILocation} in
  valid IR.

  Since bitcode has a debug record after the instruction
  that it precedes, a record can refer to the result of that
  instruction, which it does through a @tech{forward
  reference}.
}

@doc(
  method (fv :: FunctionVisitor).di_arg_list(
    args :: List.of(Value)
  )
){
  Visits a list of values as metadata
  (@tt{!DIArgList(...)}), which serves as the location of a
  @tech{debug record} whose variable is computed from
  several values. It is @tech{function-local metadata},
  which cannot be an element of a node.
}
