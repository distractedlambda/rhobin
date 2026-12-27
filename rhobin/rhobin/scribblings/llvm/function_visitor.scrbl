#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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
  class FunctionVisitor(module :: ModuleVisitor):
    nonfinal
){
  A @tech{visitor} for the body of a function, which
  @rhombus(ModuleVisitor.define) returns.
  @secref("llvm-visitors") describes what its methods have
  in common with those of @rhombus(ModuleVisitor, ~class).

  The @rhombus(module, ~datum) is the visitor of the module
  that the function belongs to. The caller of a function
  visitor can use it to add to the module whatever turns out
  to be needed during the body, such as a constant or the
  declaration of another function. For a
  @rhombus(FunctionBuilder, ~class), it is a
  @rhombus(ModuleBuilder, ~class), also statically.
}

@doc(
  method (fv :: FunctionVisitor).finish()
){
  Visits the end of the body.
}

@//=============================================================================
@section(~tag: "llvm-instruction-methods"){Methods for Instructions}

A method for an instruction visits an instruction at the
insertion point (see
@rhombus(FunctionVisitor.position_at_end)). In a builder or
text printer, it returns the instruction's result as a
@rhombus(Value, ~annot), or @rhombus(#false) if there is
none. An instruction has no result if its type would be
@rhombus(#'void), as for a store or for a call of a function
that returns @rhombus(#'void).

These arguments mean the same for all of the methods that
have them:
@itemlist(
  @item{The @rhombus(~name) is the name of the instruction's
  result. An instruction that turns out to have no result
  must not have a name.},

  @item{The @rhombus(~metadata) is a map from the kinds of
  the instruction's metadata attachments (as for
  @rhombus(ModuleVisitor.attach_metadata)) to nodes. An
  instruction has at most one attachment of each kind.})

The debug location of an instruction is not an attachment in
bitcode. LLVM's reader accepts a @rhombus("dbg") attachment
as one, however, and so does a builder, but only for an
instruction without a debug location (see
@rhombus(FunctionVisitor.set_debug_loc)).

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
){
  Adds an empty basic block to the end of the function. The
  first block is the function's entry block.

  Every block must have at least one instruction. The last
  must be a @tech{terminator}, and no other can be.
}

@doc(
  method (fv :: FunctionVisitor).position_at_end(
    block :: Block
  )
){
  Sets the insertion point to the end of the
  @rhombus(block), so that the instructions visited next
  belong to it.
}

@doc(
  method (fv :: FunctionVisitor).forward(type :: Type)
  method (fv :: FunctionVisitor).resolve(
    forward :: Value,
    value :: Value
  )
){
  Returns a @tech{forward reference} to a value of the
  @rhombus(type) that is visited later, or resolves one, so
  that the @rhombus(forward) stands for the @rhombus(value).

  The @rhombus(value) must be of that type, and a forward
  reference can be resolved only once.
}

@//=============================================================================
@section(~tag: "llvm-terminators"){Terminators}

A @deftech{terminator} ends a block. Besides those in this
section, the terminators are:
@itemlist(
  @item{@rhombus(FunctionVisitor.call_br);},

  @item{@rhombus(FunctionVisitor.invoke) and
  @rhombus(FunctionVisitor.resume); and},

  @item{@rhombus(FunctionVisitor.catch_switch),
  @rhombus(FunctionVisitor.catch_ret), and
  @rhombus(FunctionVisitor.cleanup_ret).})

@doc(
  method (fv :: FunctionVisitor).ret(
    value :: Value,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
  method (fv :: FunctionVisitor).ret_void(
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a return from the function, with the
  @rhombus(value) as its result (@tt{ret}) or without one
  (@tt{ret void}).
}

@doc(
  method (fv :: FunctionVisitor).br(
    dest :: Block,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits an unconditional branch to the block @rhombus(dest)
  (@tt{br}).
}

@doc(
  method (fv :: FunctionVisitor).cond_br(
    cond :: Value,
    then :: Block,
    else :: Block,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a conditional branch (@tt{br}) to @rhombus(then) if
  the @rhombus(cond) is true, or else to @rhombus(else). The
  @rhombus(cond) must be of type @rhombus(i1).
}

@doc(
  method (fv :: FunctionVisitor).switch(
    value :: Value,
    default :: Block,
    cases :: List.of([Value, Block]) = [],
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a multiway branch (@tt{switch}). Each of the
  @rhombus(cases) is a list of an integer @tech{constant}
  and the block to branch to if the @rhombus(value) is equal
  to it. A value that is equal to none of them branches to
  the @rhombus(default) block.

  The @rhombus(value) must be an integer, and each case's
  constant must be of the same type.
}

@doc(
  method (fv :: FunctionVisitor).indirect_br(
    address :: Value,
    dests :: List.of(Block),
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits an indirect branch (@tt{indirectbr}) to the block
  at the @rhombus(address), which must be a pointer (see
  @rhombus(ModuleVisitor.block_address)). The behavior is
  defined only if the block is one of the @rhombus(dests).
}

@doc(
  method (fv :: FunctionVisitor).unreachable(
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a marker of a point that execution never reaches
  (@tt{unreachable}).
}

@//=============================================================================
@section(~tag: "llvm-operations"){Arithmetic and Conversions}

@doc(
  method (fv :: FunctionVisitor).binary(
    op :: BinaryOp,
    lhs :: Value,
    rhs :: Value,
    ~flags: flags :: Set.of(BinaryFlag) = Set{},
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{},
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a binary operation. The operands must have the same
  type, which is also that of the result:
  @itemlist(
    @item{floating-point, or a vector of floating-point
    numbers, if the @rhombus(op) is a floating-point
    operation; or},

    @item{an integer, or a vector of integers, otherwise.})

  Each flag is allowed only on some operations:
  @table(
    [@elem{Flag}, @elem{Operations}],
    [@elem{@rhombus(#'nuw), @rhombus(#'nsw)},
     @elem{@rhombus(#'add), @rhombus(#'sub), @rhombus(#'mul), @rhombus(#'shl)}],
    [@rhombus(#'exact),
     @elem{@rhombus(#'udiv), @rhombus(#'sdiv), @rhombus(#'lshr), @rhombus(#'ashr)}],
    [@rhombus(#'disjoint), @rhombus(#'or)],
    [@elem{any @rhombus(~fast_math) flag}, @elem{floating-point operations}],
  )
}

@doc(
  method (fv :: FunctionVisitor).fneg(
    value :: Value,
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{},
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a floating-point negation. The @rhombus(value) must
  be floating-point, or a vector of floating-point numbers,
  and the result has its type.
}

@doc(
  method (fv :: FunctionVisitor).cast(
    op :: CastOp,
    value :: Value,
    type :: Type,
    ~flags: flags :: Set.of(CastFlag) = Set{},
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{},
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a conversion of the @rhombus(value) to the
  @rhombus(type). The @rhombus(op) must be able to convert
  between the types; a @rhombus(#'zext) to a narrower type
  is an error, for instance.

  Each flag is allowed only on some operations:
  @table(
    [@elem{Flag}, @elem{Operations}],
    [@elem{@rhombus(#'nuw), @rhombus(#'nsw)}, @rhombus(#'trunc)],
    [@rhombus(#'nneg), @elem{@rhombus(#'zext), @rhombus(#'uitofp)}],
    [@elem{any @rhombus(~fast_math) flag},
     @elem{@rhombus(#'uitofp), @rhombus(#'sitofp), @rhombus(#'fptrunc), @rhombus(#'fpext)}],
  )
}

@//=============================================================================
@section(~tag: "llvm-comparisons"){Comparisons and Choices}

@doc(
  method (fv :: FunctionVisitor).icmp(
    pred :: ICmpPredicate,
    lhs :: Value,
    rhs :: Value,
    ~samesign: samesign :: Boolean = #false,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a comparison of integers or pointers by the
  predicate @rhombus(pred). The operands must have the same
  type: an integer, a pointer, or a vector of either.

  The result is a @rhombus(i1), or a vector of them if the
  operands are vectors.
}

@doc(
  method (fv :: FunctionVisitor).fcmp(
    pred :: FCmpPredicate,
    lhs :: Value,
    rhs :: Value,
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{},
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a comparison of floating-point numbers by the
  predicate @rhombus(pred). The operands must have the same
  type, which must be floating-point or a vector of
  floating-point numbers. The result is as for
  @rhombus(FunctionVisitor.icmp).
}

@doc(
  method (fv :: FunctionVisitor).select(
    cond :: Value,
    then :: Value,
    else :: Value,
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{},
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a choice between the values @rhombus(then) and
  @rhombus(else), which must have the same type.

  The @rhombus(cond) must be a @rhombus(i1), or a vector of
  them to choose elementwise.

  Fast-math flags are allowed only if the type of the result
  is floating-point in the sense of LLVM's
  @tt{FPMathOperator}:
  @itemlist(
    @item{a floating-point type;},

    @item{a vector of one;},

    @item{an array of either, possibly nested; or},

    @item{an unnamed struct whose elements are all of the
    same scalar or vector type of these.})
}

@doc(
  method (fv :: FunctionVisitor).phi(
    type :: Type,
    incoming :: List.of([Value, Block]) = [],
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{},
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a choice among the @rhombus(incoming) values by
  where control comes from. Each is given as a list of the
  value and the predecessor block from which control arrives
  when it is chosen. The value must be of the
  @rhombus(type), which is also that of the result.

  Fast-math flags are allowed as for
  @rhombus(FunctionVisitor.select).

  A builder can also add incoming values later, with
  @rhombus(FunctionBuilder.add_incoming).
}

@doc(
  method (fv :: FunctionVisitor).freeze(
    value :: Value,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a use of the @rhombus(value), or of an arbitrary
  but fixed value of its type if the @rhombus(value) is
  @tt{undef} or @tt{poison}.
}

@//=============================================================================
@section(~tag: "llvm-aggregates"){Aggregates and Vectors}

@doc(
  method (fv :: FunctionVisitor).extract_value(
    agg :: Value,
    indices :: List.of(Nat),
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
  method (fv :: FunctionVisitor).insert_value(
    agg :: Value,
    value :: Value,
    indices :: List.of(Nat),
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits an extraction of an element of the struct or array
  @rhombus(agg), or a copy of @rhombus(agg) in which that
  element is replaced by the @rhombus(value).

  The @rhombus(indices) are the path to the element. They
  must be nonempty and valid for the type of @rhombus(agg),
  and must not lead into a vector. The @rhombus(value) must
  have the type of the element.
}

@doc(
  method (fv :: FunctionVisitor).extract_element(
    vec :: Value,
    index :: Value,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
  method (fv :: FunctionVisitor).insert_element(
    vec :: Value,
    value :: Value,
    index :: Value,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits an extraction of an element of the vector
  @rhombus(vec), or a copy of @rhombus(vec) in which that
  element is replaced by the @rhombus(value).

  The @rhombus(index) must be an integer (of any width), and
  the @rhombus(value) must be of the vector's element type.
}

@doc(
  method (fv :: FunctionVisitor).shuffle_vector(
    v1 :: Value,
    v2 :: Value,
    mask :: List.of(maybe(Nat)),
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a vector of elements of the vectors @rhombus(v1)
  and @rhombus(v2), which must be of the same type. Each
  element of the @rhombus(mask) is an index into their
  concatenation, or @rhombus(#false) for @tt{poison}.

  The result has the element type of @rhombus(v1) and the
  length of the @rhombus(mask), and is scalable iff
  @rhombus(v1) is.

  The @rhombus(mask) must be nonempty, and its elements less
  than 2@superscript{31}. If @rhombus(v1) is scalable, they
  must be all @rhombus(0) or all @rhombus(#false), since
  only those masks can be written for scalable vectors.

  Decoding fails with an error for a mask that is a splat of
  more than 2@superscript{20} elements.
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
    ~swifterror: swifterror :: Boolean = #false,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits an allocation of stack space for @rhombus(count)
  values of the @rhombus(type), or for one if the
  @rhombus(count) is @rhombus(#false). The result is a
  pointer in the @rhombus(addrspace).

  The @rhombus(count) must be an integer. Without an
  @rhombus(align), the alignment is that of the
  @rhombus(type), which must then have a size (and so cannot
  be or contain an opaque struct, for instance).
}

@doc(
  method (fv :: FunctionVisitor).load(
    type :: Type,
    ptr :: Value,
    ~align: align :: maybe(Alignment) = #false,
    ~volatile: volatile :: Boolean = #false,
    ~ordering: ordering :: Ordering = #'not_atomic,
    ~syncscope: syncscope :: String = "",
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
  method (fv :: FunctionVisitor).store(
    value :: Value,
    ptr :: Value,
    ~align: align :: maybe(Alignment) = #false,
    ~volatile: volatile :: Boolean = #false,
    ~ordering: ordering :: Ordering = #'not_atomic,
    ~syncscope: syncscope :: String = "",
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a load of a value of the @rhombus(type) from the
  address @rhombus(ptr), or a store of the @rhombus(value)
  there. The @rhombus(ptr) must be a pointer.

  The type of the value must not be @rhombus(#'void),
  @rhombus(#'label), @rhombus(#'metadata),
  @rhombus(#'token), @rhombus(#'x86_amx), or a function
  type. Without an @rhombus(align), it must have a size, as
  for @rhombus(FunctionVisitor.alloca).

  The access is atomic iff the @rhombus(ordering) is not
  @rhombus(#'not_atomic):
  @itemlist(
    @item{An atomic access must have an @rhombus(align).},

    @item{The @rhombus(ordering) of a load must not be
    @rhombus(#'release) or @rhombus(#'acq_rel).},

    @item{The @rhombus(ordering) of a store must not be
    @rhombus(#'acquire) or @rhombus(#'acq_rel).},

    @item{The @rhombus(syncscope) names the synchronization
    scope of an atomic access: @rhombus("") for the system
    scope (the default in textual IR), or
    @rhombus("singlethread") for a single thread, for
    instance. For a non-atomic access, it must be
    @rhombus("").})
}

@doc(
  method (fv :: FunctionVisitor).gep(
    source_type :: Type,
    base :: Value,
    indices :: List.of(Value),
    ~flags: flags :: Set.of(GepFlag) = Set{},
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits an address computation (@tt{getelementptr}) from
  the @rhombus(base) pointer, by the @rhombus(indices) into
  the @rhombus(source_type).

  The @rhombus(indices) must be integers, or vectors of
  them. Those after the first must lead to an element of the
  @rhombus(source_type), where an index into a struct must
  be a constant @tt{i32} (or a vector of equal ones) that is
  less than the number of its elements.

  The result is a pointer in the address space of the
  @rhombus(base), or a vector of such pointers if the
  @rhombus(base) or any index is a vector.
}

@//=============================================================================
@section(~tag: "llvm-atomics"){Atomic Operations}

See also @rhombus(FunctionVisitor.load) and
@rhombus(FunctionVisitor.store), which can be atomic, and
which describe the @rhombus(~syncscope).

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
    ~align: align :: maybe(Alignment) = #false,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits an atomic compare-and-exchange, which compares the
  value at the address @rhombus(ptr) to @rhombus(cmp), and
  replaces it with @rhombus(new) if they are equal. The
  result is a literal struct of the loaded value and a
  @rhombus(i1) that indicates success (@tt{{ @italic{T}, i1
  }}).

  @itemlist(
    @item{The @rhombus(new) must be of the type of
    @rhombus(cmp).},

    @item{Neither ordering can be @rhombus(#'not_atomic) or
    @rhombus(#'unordered).},

    @item{The @rhombus(failure) ordering cannot be
    @rhombus(#'release) or @rhombus(#'acq_rel), either.})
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
    ~elementwise: elementwise :: Boolean = #false,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits an atomic read-modify-write (@tt{atomicrmw}), which
  replaces the value at the address @rhombus(ptr) with the
  result of the @rhombus(op) on it and the @rhombus(value).
  The result is the original value, of the type of
  @rhombus(value).

  The @rhombus(ordering) must not be @rhombus(#'not_atomic)
  or @rhombus(#'unordered).

  The @rhombus(elementwise) flag makes an operation on a
  vector atomic only for each element.
}

@doc(
  method (fv :: FunctionVisitor).fence(
    ordering :: Ordering,
    ~syncscope: syncscope :: String = "",
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a memory fence, whose @rhombus(ordering) must be
  @rhombus(#'acquire), @rhombus(#'release),
  @rhombus(#'acq_rel), or @rhombus(#'seq_cst).
}

@//=============================================================================
@section(~tag: "llvm-calls"){Calls}

@doc(
  method (fv :: FunctionVisitor).call(
    type :: Type.Function,
    callee :: Value,
    args :: List.of(Value),
    ~cc: cc :: CallingConv = #'ccc,
    ~attributes: attributes :: AttributeList = AttributeList(),
    ~tail: tail :: TailKind = #'none,
    ~fast_math: fast_math :: Set.of(FastMathFlag) = Set{},
    ~bundles: bundles :: List.of([Bytes || ReadableString, List.of(Value)]) = [],
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a call of the @rhombus(callee) as a function of the
  @rhombus(type). The result has the @rhombus(type)'s result
  type.

  @itemlist(
    @item{The @rhombus(callee) must be a pointer, or the
    result of @rhombus(ModuleVisitor.inline_asm).},

    @item{The @rhombus(args) must match the parameters of
    the @rhombus(type) in number and types, but a variadic
    function can have more. An argument for a parameter of
    type @rhombus(#'metadata) must be the result of
    @rhombus(FunctionVisitor.metadata_value).},

    @item{The @rhombus(cc) is the calling convention, the
    @rhombus(attributes) are those of the call site, and the
    @rhombus(tail) is the tail-call marker.},

    @item{The @rhombus(fast_math) flags are allowed only for
    a floating-point result, as for
    @rhombus(FunctionVisitor.select).},

    @item{Each of the @rhombus(bundles) is an operand bundle
    (as in @tt{[ "deopt"(i32 1) ]}): a list of its tag and a
    list of its inputs, which can include metadata. A call
    within a funclet has a @rhombus(#"funclet") bundle (see
    @secref("llvm-funclets")).})

  Metadata as a variadic argument is best avoided. LLVM
  writes it as if it were a value, and its reader can tell
  them apart only by comparing the metadata's ID to the
  call's. A module builder fails to finish a module in which
  LLVM would read such an argument as a value.
}

@doc(
  method (fv :: FunctionVisitor).metadata_value(metadata)
){
  Visits metadata as an operand (@tt{metadata ...}). It can
  only be an argument of a call, as is common for
  intrinsics, or an input of an operand bundle.

  The @rhombus(metadata) is a string, a node, a
  @tech{constant}, or @deftech{function-local metadata},
  which is one of these:
  @itemlist(
    @item{a parameter or the result of an instruction (as in
    @tt{metadata i32 %x}); or},

    @item{the result of
    @rhombus(FunctionVisitor.di_arg_list).})
}

@doc(
  method (fv :: FunctionVisitor).va_arg(
    type :: Type,
    list :: Value,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a retrieval of the next variadic argument, of the
  @rhombus(type), from the @tt{va_list} at the address
  @rhombus(list).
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
    ~bundles: bundles :: List.of([Bytes || ReadableString, List.of(Value)]) = [],
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a @tech{terminator} that is a call (as for
  @rhombus(FunctionVisitor.call)) that then branches to the
  block @rhombus(default), or else to one of the
  @rhombus(indirect) blocks (@tt{callbr}).

  This corresponds to GNU C's @tt{asm goto}: the
  @rhombus(callee) is inline assembly, whose label
  constraints (@tt{!i}) refer to the @rhombus(indirect)
  blocks, in order. LLVM also allows a few intrinsics as the
  callee, which its verifier checks.
}

@//=============================================================================
@section(~tag: "llvm-exceptions"){Exception Handling with Landing Pads}

@doc(
  method (fv :: FunctionVisitor).invoke(
    type :: Type.Function,
    callee :: Value,
    args :: List.of(Value),
    normal :: Block,
    unwind :: Block,
    ~cc: cc :: CallingConv = #'ccc,
    ~attributes: attributes :: AttributeList = AttributeList(),
    ~bundles: bundles :: List.of([Bytes || ReadableString, List.of(Value)]) = [],
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a @tech{terminator} that is a call that can unwind.
  The call is as for @rhombus(FunctionVisitor.call). If it
  returns, it branches to the block @rhombus(normal); if it
  unwinds, to the block @rhombus(unwind).

  The @rhombus(unwind) block must start with a landing pad
  or, for funclet-based exception handling (see
  @secref("llvm-funclets")), a catchswitch or cleanup pad,
  which LLVM's verifier checks, rather than a builder.
}

@doc(
  method (fv :: FunctionVisitor).landing_pad(
    type :: Type,
    clauses :: List.of([matching(#'catch || #'filter), Value]) = [],
    ~cleanup: cleanup :: Boolean = #false,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits the landing pad at the start of a block to which a
  @rhombus(FunctionVisitor.invoke) unwinds. The result is a
  value of the @rhombus(type) that describes the exception.

  Each of the @rhombus(clauses) is a list of its kind (as
  for a @tt{catch} or @tt{filter} clause in textual IR) and
  its value. The @rhombus(cleanup) flag corresponds to the
  @tt{cleanup} keyword.
}

@doc(
  method (fv :: FunctionVisitor).resume(
    value :: Value,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a @tech{terminator} that resumes the propagation of
  the exception that the @rhombus(value) describes, as
  produced by a landing pad.
}

@//=============================================================================
@section(~tag: "llvm-funclets"){Exception Handling with Funclets}

On Windows (with the personalities @tt{__CxxFrameHandler3}
and @tt{__C_specific_handler}, for example), exception
handling uses @deftech{funclets} instead of landing pads. A
funclet is a region of a function, for a handler or cleanup,
that the personality may run as a function of its own.

A funclet starts with a pad, which produces a value of type
@rhombus(#'token). Other instructions in the funclet refer
to it:
@itemlist(
  @item{the catchret or cleanupret that leaves the
  funclet;},

  @item{a nested pad or catchswitch, as its
  @rhombus(parent); and},

  @item{calls and invokes, as the input of their
  @rhombus(#"funclet") operand bundles.})

These conventions apply to all methods in this section:
@itemlist(
  @item{The @rhombus(parent) of an instruction that is not
  within a funclet is @tt{none}, which is the result of
  @rhombus(ModuleVisitor.null) for the type
  @rhombus(#'token).},

  @item{An @rhombus(unwind) of @rhombus(#false) unwinds to
  the caller (@tt{unwind to caller}).},

  @item{A @rhombus(parent) or @rhombus(pad) must be of type
  @rhombus(#'token). LLVM's verifier checks the rest, such
  as that each refers to the right kind of instruction.})

@doc(
  method (fv :: FunctionVisitor).catch_switch(
    parent :: Value,
    handlers :: List.of(Block),
    ~unwind: unwind :: maybe(Block) = #false,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a @tech{terminator} that dispatches an exception to
  one of the @rhombus(handlers), or else unwinds to the
  block @rhombus(unwind) (@tt{catchswitch within
  @italic{parent} [label @italic{handler}, ...] unwind
  @italic{...}}).

  Each handler is a block that starts with a catch pad. The
  result is a @rhombus(#'token) for the handlers' pads to
  refer to.
}

@doc(
  method (fv :: FunctionVisitor).catch_pad(
    parent :: Value,
    args :: List.of(Value) = [],
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits the pad at the start of a handler's funclet, whose
  @rhombus(parent) is its catchswitch.

  The personality interprets the @rhombus(args). For
  @tt{__CxxFrameHandler3}, for example, they are a type
  descriptor, flags, and the address of the exception
  object's variable.
}

@doc(
  method (fv :: FunctionVisitor).cleanup_pad(
    parent :: Value,
    args :: List.of(Value) = [],
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits the pad at the start of a cleanup's funclet, whose
  @rhombus(parent) is the enclosing pad (or @tt{none}). The
  personality interprets the @rhombus(args).
}

@doc(
  method (fv :: FunctionVisitor).catch_ret(
    pad :: Value,
    dest :: Block,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a @tech{terminator} that leaves the funclet of a
  catch pad for the block @rhombus(dest), which ends the
  handling of the exception (@tt{catchret from @italic{pad}
  to label @italic{dest}}).
}

@doc(
  method (fv :: FunctionVisitor).cleanup_ret(
    pad :: Value,
    ~unwind: unwind :: maybe(Block) = #false,
    ~metadata: metadata :: Map.of(String, Metadata) = {}
  )
){
  Visits a @tech{terminator} that leaves the funclet of a
  cleanup pad, and continues the exception's propagation by
  unwinding to the block @rhombus(unwind) (@tt{cleanupret}).
}

@//=============================================================================
@section(~tag: "llvm-debug"){Debug Locations and Records}

These methods refer to nodes of debug information (see
@secref("llvm-debug-info")). LLVM's verifier, rather than a
builder, checks that they are of the right kinds.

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
  visited from then on (@tt{!dbg !DILocation(...)}), until
  it is set again or cleared. This is much like
  @tt{SetCurrentDebugLocation} of LLVM's @tt{IRBuilder}.

  The arguments are as for
  @rhombus(DebugInfoVisitor.di_location), and are limited to
  the sizes in which LLVM keeps them.

  Bitcode writes the location of an instruction as the
  fields of a record, of which LLVM's reader makes a uniqued
  @tt{DILocation}. Whether it was a distinct node is not
  preserved, even by LLVM.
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
  visited next. LLVM uses debug records instead of calls to
  intrinsics such as @tt{llvm.dbg.value}.

  Each method corresponds to the record of the same name in
  textual IR (e.g., @tt{#dbg_value}), with its operands in
  the same order:
  @table(
    [@elem{Argument}, @elem{What it is, in valid IR}],
    [@elem{@rhombus(value), @rhombus(address)}, @elem{a value or metadata, as for @rhombus(FunctionVisitor.metadata_value)}],
    [@rhombus(variable), @rhombus(DebugInfoVisitor.di_local_variable)],
    [@elem{@rhombus(expression), @rhombus(address_expression)}, @rhombus(DebugInfoVisitor.di_expression)],
    [@rhombus(assign_id), @rhombus(DebugInfoVisitor.di_assign_id)],
    [@rhombus(label), @rhombus(DebugInfoVisitor.di_label)],
    [@rhombus(location), @rhombus(DebugInfoVisitor.di_location)],
  )

  The @rhombus(value) or @rhombus(address) is typically a
  parameter, the result of an instruction, a
  @tech{constant}, or a list from
  @rhombus(FunctionVisitor.di_arg_list).

  Bitcode has a debug record after the instruction that it
  precedes, so a record can refer to the result of that
  instruction, through a @tech{forward reference}.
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
