#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/llvm/attribute open
      rhobin/llvm/type open
      rhombus open)

@title(~tag: "llvm-attributes"){Attributes}

@docmodule(~open, rhobin/llvm/attribute)

Attributes are plain data, which compare with @rhombus(==).

@doc(
  class AttributeList(
    ~function: function :: Set.of(Attribute) = Set{},
    ~ret: ret :: Set.of(Attribute) = Set{},
    ~params: params :: List.of(Set.of(Attribute)) = [])
){
  The attributes of a function (or a call), of its result,
  and of each of its parameters (or arguments), in order. A
  parameter without a set has no attributes.

  Within a set, no two attributes can have the same kind
  (or, for string attributes, the same key).

  The constructor drops trailing empty sets from
  @rhombus(params), so that equal attribute lists compare
  equal.
}

@doc(
  property (attrs :: AttributeList).is_empty :: Boolean
){
  Whether there are no attributes at all.
}

@//=============================================================================
@section(~tag: "llvm-attribute-forms"){Forms of Attributes}

@doc(
  annot.macro 'Attribute'
){
  Satisfied by an attribute, which has one of the following
  forms. Each form allows only some kinds, and a module
  builder fails with an error for any other:
  @table(
    [@elem{Form}, @elem{Kinds}],
    [@rhombus(AttrKind, ~annot), @elem{all that are not listed below, such as @rhombus(#'nounwind)}],
    [@rhombus(IntAttr, ~class),
     @elem{@rhombus(#'align), @rhombus(#'alignstack), @rhombus(#'allockind), @rhombus(#'allocsize), @rhombus(#'captures), @rhombus(#'dead_on_return), @rhombus(#'denormal_fpenv), @rhombus(#'dereferenceable), @rhombus(#'dereferenceable_or_null), @rhombus(#'memory), @rhombus(#'nofpclass), @rhombus(#'uwtable), @rhombus(#'vscale_range)}],
    [@rhombus(TypeAttr, ~class),
     @elem{@rhombus(#'byval), @rhombus(#'byref), @rhombus(#'elementtype), @rhombus(#'inalloca), @rhombus(#'preallocated), @rhombus(#'sret)}],
    [@rhombus(RangeAttr, ~class), @rhombus(#'range)],
    [@rhombus(RangeListAttr, ~class), @rhombus(#'initializes)],
    [@rhombus(StringAttr, ~class), @elem{none; it has a key instead}],
  )

  There are two exceptions:
  @itemlist(
    @item{@rhombus(#'byval), @rhombus(#'sret),
    @rhombus(#'inalloca), @rhombus(#'uwtable), and
    @rhombus(#'dead_on_return) can also be used alone, since
    LLVM's reader upgrades them.},

    @item{A kind that is a number is not checked.})
}

@doc(
  class IntAttr(kind :: AttrKind, value :: Nat)
){
  An attribute with an integer argument, by its
  @rhombus(value) as encoded in bitcode:
  @table(
    [@elem{Textual IR}, @elem{Value}],
    [@tt{align 8}, @rhombus(8)],
    [@tt{uwtable(sync)}, @rhombus(1)],
    [@tt{uwtable(async)}, @rhombus(2)],
    [@elem{@tt{memory(...)}, @tt{allocsize(...)}}, @elem{the arguments, packed as LLVM does}],
  )

  The value of @tt{memory} also includes a version number in
  its bits from 56.
}

@doc(
  class StringAttr(
    key :: Bytes || ReadableString,
    value :: Bytes || ReadableString = #"")
){
  A string attribute (@tt{"@italic{key}"="@italic{value}"}),
  where a @rhombus(value) of @rhombus(#"") means that it has
  only a key (@tt{"@italic{key}"}). Neither can contain a
  NUL byte.
}

@doc(
  class TypeAttr(kind :: AttrKind, type :: maybe(Type) = #false)
){
  An attribute with a type argument, such as
  @tt{sret(%struct.S)}. A @rhombus(type) of @rhombus(#false)
  represents a type attribute without a type, which bitcode
  can also record.
}

@doc(
  class RangeAttr(
    kind :: AttrKind,
    bits :: Int.in(1, 8388608),
    lower :: Nat,
    upper :: Nat,
  )
){
  An attribute with a range of @rhombus(bits)-bit integers
  as its argument, as in @tt{range(i8 1, 10)}. The range
  runs from @rhombus(lower) (inclusive) to @rhombus(upper)
  (exclusive), wrapping around.

  The constructor accepts any integers as bounds, and keeps
  them modulo 2@superscript{@rhombus(bits)}.
}

@doc(
  property (attr :: RangeAttr).signed_lower :: Int
  property (attr :: RangeAttr).signed_upper :: Int
){
  The bounds of the range as signed numbers.
}

@doc(
  class RangeListAttr(
    kind :: AttrKind,
    bits :: Int.in(1, 8388608),
    ranges :: List.of(Pair.of(Nat, Nat)),
  )
){
  An attribute with a list of ranges as its argument, as in
  @tt{initializes((0, 4), (8, 12))}. Each is a pair of a
  lower and an upper bound, which are as for
  @rhombus(RangeAttr, ~class). The @rhombus(ranges) cannot
  be empty.
}

@//=============================================================================
@section(~tag: "llvm-attribute-kinds"){Kinds of Attributes}

@doc(
  enum AttrKind
  | ~is_a PosInt
  | align
  | alwaysinline
  | byval
  | inlinehint
  | inreg
  | minsize
  | naked
  | nest
  | noalias
  | nobuiltin
  | nocapture
  | noduplicate
  | noimplicitfloat
  | noinline
  | nonlazybind
  | noredzone
  | noreturn
  | nounwind
  | optsize
  | readnone
  | readonly
  | returned
  | returns_twice
  | signext
  | alignstack
  | ssp
  | sspreq
  | sspstrong
  | sret
  | sanitize_address
  | sanitize_thread
  | sanitize_memory
  | uwtable
  | zeroext
  | builtin
  | cold
  | optnone
  | inalloca
  | nonnull
  | jumptable
  | dereferenceable
  | dereferenceable_or_null
  | convergent
  | safestack
  | argmemonly
  | swiftself
  | swifterror
  | norecurse
  | inaccessiblememonly
  | inaccessiblemem_or_argmemonly
  | allocsize
  | writeonly
  | speculatable
  | strictfp
  | sanitize_hwaddress
  | nocf_check
  | optforfuzzing
  | shadowcallstack
  | speculative_load_hardening
  | immarg
  | willreturn
  | nofree
  | nosync
  | sanitize_memtag
  | preallocated
  | nomerge
  | null_pointer_is_valid
  | noundef
  | byref
  | mustprogress
  | nocallback
  | hot
  | noprofile
  | vscale_range
  | swiftasync
  | nosanitize_coverage
  | elementtype
  | disable_sanitizer_instrumentation
  | nosanitize_bounds
  | allocalign
  | allocptr
  | allockind
  | presplitcoroutine
  | fn_ret_thunk_extern
  | skipprofile
  | memory
  | nofpclass
  | optdebug
  | writable
  | coro_only_destroy_when_complete
  | dead_on_unwind
  | range
  | sanitize_numerical_stability
  | initializes
  | hybrid_patchable
  | sanitize_realtime
  | sanitize_realtime_blocking
  | coro_elide_safe
  | noext
  | nodivergencesource
  | sanitize_type
  | captures
  | dead_on_return
  | sanitize_alloc_token
  | nocreateundeforpoison
  | denormal_fpenv
  | nooutline
  | flatten
  | noipa
){
  The kind of an attribute. Each symbol is the attribute's
  name in textual IR, and other kinds are represented by
  their numbers in bitcode.

  Some of the kinds are ones that LLVM 23 no longer has, but
  still reads:
  @table(
    [@elem{Kind}, @elem{Now}],
    [@rhombus(#'nocapture), @tt{captures(none)}],
    [@elem{@rhombus(#'argmemonly), @rhombus(#'inaccessiblememonly), @rhombus(#'inaccessiblemem_or_argmemonly)}, @elem{forms of @tt{memory}}],
  )
}
