#lang rhombus/scribble/manual

@(import:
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
  property (attrs :: AttributeList).is_empty :: Boolean
){
  The attributes of a function (or a call), of its result,
  and of each of its parameters (or arguments), in order.
  The constructor drops trailing empty sets from
  @rhombus(params), so that equal attribute lists compare
  equal; a parameter without a set has no attributes. The
  @rhombus(AttributeList.is_empty) property reports whether
  there are no attributes at all.

  Within a set, no two attributes can have the same kind
  (or, for string attributes, the same key).
}

@doc(
  annot.macro 'Attribute'
){
  Satisfied by an attribute, which is an
  @rhombus(AttrKind, ~annot) (for an attribute that is only
  a kind, such as @tt{nounwind}), an
  @rhombus(IntAttr, ~class), a @rhombus(StringAttr, ~class),
  a @rhombus(TypeAttr, ~class), a
  @rhombus(RangeAttr, ~class), or a
  @rhombus(RangeListAttr, ~class).

  A module builder fails with an error if an attribute's
  kind does not belong to its form; more specifically, the
  kind of an @rhombus(IntAttr, ~class) must be one of
  @rhombus(#'align), @rhombus(#'alignstack),
  @rhombus(#'allockind), @rhombus(#'allocsize),
  @rhombus(#'captures), @rhombus(#'dead_on_return),
  @rhombus(#'denormal_fpenv), @rhombus(#'dereferenceable),
  @rhombus(#'dereferenceable_or_null), @rhombus(#'memory),
  @rhombus(#'nofpclass), @rhombus(#'uwtable), and
  @rhombus(#'vscale_range); that of a
  @rhombus(TypeAttr, ~class) must be one of
  @rhombus(#'byval), @rhombus(#'byref),
  @rhombus(#'elementtype), @rhombus(#'inalloca),
  @rhombus(#'preallocated), and @rhombus(#'sret); that of a
  @rhombus(RangeAttr, ~class) must be @rhombus(#'range);
  that of a @rhombus(RangeListAttr, ~class) must be
  @rhombus(#'initializes); and a kind alone must be none of
  those, except that it can be @rhombus(#'byval),
  @rhombus(#'sret), @rhombus(#'inalloca),
  @rhombus(#'uwtable), or @rhombus(#'dead_on_return), which
  LLVM's reader upgrades. A kind that is a number is not
  checked.
}

@doc(
  class IntAttr(kind :: AttrKind, value :: Nat)
){
  An attribute with an integer argument, by its
  @rhombus(value) as encoded in bitcode; e.g., the value of
  @tt{align 8} is @rhombus(8), but that of
  @tt{uwtable(async)} is @rhombus(2) (and that of
  @tt{uwtable(sync)} is @rhombus(1)), and @tt{memory} and
  @tt{allocsize} pack their arguments into the value as LLVM
  does (where @tt{memory} also includes a version number in
  its bits from 56).
}

@doc(
  class StringAttr(
    key :: Bytes || ReadableString,
    value :: Bytes || ReadableString = #"")
){
  A string attribute (@tt{"@italic{key}"="@italic{value}"}),
  where a @rhombus(value) of @rhombus(#"") means that it has
  only a key (@tt{"@italic{key}"}). Neither the
  @rhombus(key) nor the @rhombus(value) can contain a NUL
  byte.
}

@doc(
  class TypeAttr(kind :: AttrKind, type :: maybe(Type) = #false)
){
  An attribute with a type argument, such as
  @tt{sret(%struct.S)}; a @rhombus(type) of @rhombus(#false)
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
  property (attr :: RangeAttr).signed_lower :: Int
  property (attr :: RangeAttr).signed_upper :: Int
){
  An attribute with a range of @rhombus(bits)-bit integers
  as its argument (as in @tt{range(i8 1, 10)}), which runs
  from @rhombus(lower) (inclusive) to @rhombus(upper)
  (exclusive), wrapping around. The constructor accepts any
  integers as bounds and keeps them modulo
  2@superscript{@rhombus(bits)}; the
  @rhombus(RangeAttr.signed_lower) and
  @rhombus(RangeAttr.signed_upper) properties report them as
  signed numbers.
}

@doc(
  class RangeListAttr(
    kind :: AttrKind,
    bits :: Int.in(1, 8388608),
    ranges :: List.of(Pair.of(Nat, Nat)),
  )
){
  An attribute with a list of ranges as its argument (as in
  @tt{initializes((0, 4), (8, 12))}), each a pair of a lower
  and an upper bound as for @rhombus(RangeAttr, ~class),
  which the constructor keeps in the same way. The
  @rhombus(ranges) cannot be empty.
}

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
  The kind of an attribute, where each enumerated symbol is
  the attribute's name in textual IR; other kinds are
  represented by their numbers in bitcode. The kinds include
  some that LLVM 23 no longer has, but still reads:
  @rhombus(#'nocapture) (now @tt{captures(none)}), and
  @rhombus(#'argmemonly), @rhombus(#'inaccessiblememonly),
  and @rhombus(#'inaccessiblemem_or_argmemonly) (now forms
  of @tt{memory}).
}
