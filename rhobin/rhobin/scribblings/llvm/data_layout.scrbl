#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/llvm/data_layout open
      rhobin/llvm/global open
      rhobin/llvm/module_visitor open
      rhobin/llvm/type open
      rhombus open)

@(def llvm_eval = make_rhombus_eval())

@examples(
  ~eval: llvm_eval
  ~hidden:
    import rhobin/llvm open
)

@title(~tag: "llvm-data-layouts"){Data Layouts}

@docmodule(~open, rhobin/llvm/data_layout)

A data layout says how a target lays out data in memory, and
so gives types their sizes and alignments. LLVM writes it as
a string, whose syntax is described in
@hyperlink("https://llvm.org/docs/LangRef.html#data-layout"){its
language reference}.

@examples(
  ~eval: llvm_eval
  ~defn:
    def dl:
      DataLayout("e-m:e-i64:64-i128:128-f80:128-n8:16:32:64-S128")
    def pair = Type.Struct([i8, i64])
  ~repl:
    dl.alloc_size(pair)
    dl.abi_alignment(pair)
    dl.struct_layout(pair).offsets
)

@//=============================================================================
@section(~tag: "llvm-data-layout-strings"){Layouts and Strings}

@doc(
  class DataLayout():
    constructor (layout :: ReadableString = "")
){
  The data layout that a string specifies. Whatever it does
  not specify has the default that LLVM gives it, so without
  an argument, the result is LLVM's default data layout. The
  constructor fails with an error if LLVM would reject the
  string.

  Data layouts compare with @rhombus(==) by what they say,
  not by how the string says it.
}

@doc(
  method (dl :: DataLayout).to_layout_string() :: String
){
  Returns a string that specifies the data layout, with all
  defaults made explicit:

  @examples(
    ~eval: llvm_eval
    ~repl:
      DataLayout().to_layout_string()
  )

  Only what has no notation is left out: that there is no
  name mangling (@tt{m}), native integer width (@tt{n}),
  stack alignment (@tt{S}), or alignment of function
  pointers (@tt{F}), and that vectors are not aligned like
  their elements (@tt{ve}).

  The string is written so that LLVM keeps the layouts of
  current targets. When LLVM reads a module, it upgrades the
  data layouts that its older versions used for some
  targets, recognizing them by their text. This has two
  consequences:
  @itemlist(
    @item{The preferred alignment of @tt{i64} is also left
    out if it and the ABI alignment are 64 bits and there is
    no @tt{i128}.},

    @item{An old layout for AMDGPU, SPIR-V, or 32-bit
    Windows may not be upgraded as the original string would
    be.})
}

@//=============================================================================
@section(~tag: "llvm-data-layout-types"){Sizes and Alignments}

These methods give the same answers as LLVM, except that
they fail with an error where LLVM's arithmetic would
overflow and give a wrong answer:
@itemlist(
  @item{when a size does not fit in 64 bits; or},

  @item{for the alignment (and hence the allocation size) of
  a vector whose width in bits does not fit in 32.})

They also fail with an error if the type does not have a
size. The types without one are
@itemlist(
  @item{@rhombus(#'void), @rhombus(#'label),
  @rhombus(#'metadata), and @rhombus(#'token);},

  @item{function types and opaque structs;},

  @item{some target extension types (see
  @rhombus(Type.TargetExt, ~class));},

  @item{structs with a scalable element, unless all elements
  are the same scalable vector type; and},

  @item{arrays and structs of any of these.})

@doc(
  method (dl :: DataLayout).size_in_bits(type :: Type)
    :: Nat || ScalableSize
  method (dl :: DataLayout).store_size(type :: Type)
    :: Nat || ScalableSize
  method (dl :: DataLayout).alloc_size(type :: Type)
    :: Nat || ScalableSize
){
  The size of a type in three senses:
  @table(
    [@elem{Method}, @elem{Unit}, @elem{What it measures}],
    [@rhombus(size_in_bits, ~datum), @elem{bits}, @elem{what holds a value of the type}],
    [@rhombus(store_size, ~datum), @elem{bytes}, @elem{what storing a value can overwrite}],
    [@rhombus(alloc_size, ~datum), @elem{bytes}, @elem{from one element to the next in an array, including any padding that aligns them}],
  )

  @examples(
    ~eval: llvm_eval
    ~repl:
      def i36 = Type.Int(36)
      [dl.size_in_bits(i36), dl.store_size(i36), dl.alloc_size(i36)]
      dl.alloc_size(Type.Vector(4, i32, ~scalable: #true))
  )
}

@doc(
  class ScalableSize(min :: Nat)
){
  The size of a scalable type (or an offset in one), which
  is @rhombus(min) times a factor that is known only at run
  time (@tt{vscale}). The size of any other type is an
  integer.
}

@doc(
  method (dl :: DataLayout).abi_alignment(type :: Type)
    :: Alignment
){
  The minimum alignment that the ABI requires of a type, in
  bytes. LLVM uses it for a load or store that has no
  alignment of its own.
}

@doc(
  method (dl :: DataLayout).preferred_alignment(type :: Type)
    :: Alignment
){
  The alignment of a type that is preferred where there is a
  choice, in bytes. LLVM uses it for an alloca that has no
  alignment of its own.
}

@doc(
  method (dl :: DataLayout).struct_layout(type :: Type.Struct)
    :: StructLayout
  class StructLayout(
    size :: Nat || ScalableSize,
    alignment :: Alignment,
    offsets :: List.of(Nat || ScalableSize),
    has_padding :: Boolean)
){
  The layout of a struct:
  @itemlist(
    @item{its @rhombus(size) and @rhombus(alignment), in
    bytes;},

    @item{the @rhombus(offsets) of its elements, in bytes;
    and},

    @item{whether it has padding between its elements or
    after them (but not whether an element itself has
    padding).})

  As in LLVM, the @rhombus(size) and @rhombus(alignment) are
  those that the elements require. If the data layout has a
  larger minimum alignment for aggregates (@tt{a}), only
  @rhombus(DataLayout.alloc_size) and
  @rhombus(DataLayout.abi_alignment) take that into account.

  @examples(
    ~eval: llvm_eval
    ~repl:
      dl.struct_layout(Type.Struct([i8, #'x86_fp80, i16]))
  )
}

@//=============================================================================
@section(~tag: "llvm-data-layout-address-spaces"){Address Spaces and Pointers}

As in LLVM, an address space that the data layout does not
specify is like address space @rhombus(0). For the
alignments of a pointer, see
@rhombus(DataLayout.abi_alignment) and
@rhombus(DataLayout.preferred_alignment).

@doc(
  property (dl :: DataLayout).program_addrspace
    :: Int.in(0, 0xFFFFFF)
  property (dl :: DataLayout).alloca_addrspace
    :: Int.in(0, 0xFFFFFF)
  property (dl :: DataLayout).global_addrspace
    :: Int.in(0, 0xFFFFFF)
){
  The address spaces of functions (@tt{P}) and allocas
  (@tt{A}), and the default for global variables (@tt{G}).
}

@doc(
  method (dl :: DataLayout).pointer_width(
    addrspace :: Int.in(0, 0xFFFFFF) = 0
  ) :: PosInt
){
  The width in bits of a pointer into an address space.
}

@doc(
  method (dl :: DataLayout).index_width(
    addrspace :: Int.in(0, 0xFFFFFF) = 0
  ) :: PosInt
){
  The width in bits of the indices (and addresses) in an
  address space.
}

@doc(
  method (dl :: DataLayout).null_pointer_value(
    addrspace :: Int.in(0, 0xFFFFFF) = 0
  ) :: Nat
){
  The bits of the null pointer of an address space, as an
  integer.
}

@doc(
  method (dl :: DataLayout).has_unstable_representation(
    addrspace :: Int.in(0, 0xFFFFFF)
  ) :: Boolean
  method (dl :: DataLayout).has_external_state(
    addrspace :: Int.in(0, 0xFFFFFF)
  ) :: Boolean
  method (dl :: DataLayout).is_non_integral(
    addrspace :: Int.in(0, 0xFFFFFF)
  ) :: Boolean
){
  Whether pointers into an address space are unusual:
  @itemlist(
    @item{their bits can change (@tt{pu} or @tt{ni});},

    @item{they have state outside of those bits (@tt{pe});
    or},

    @item{they are something other than integer addresses,
    which means that they have either of these properties or
    are wider than an index.})
}

@doc(
  method (dl :: DataLayout).addrspace_name(
    addrspace :: Int.in(0, 0xFFFFFF)
  ) :: maybe(String)
){
  The name that the data layout gives an address space, or
  @rhombus(#false) if it has none.
}

@doc(
  method (dl :: DataLayout).named_addrspace(
    name :: ReadableString
  ) :: maybe(Int.in(0, 0xFFFFFF))
){
  The address space with a name, or @rhombus(#false) if
  there is none.
}

@//=============================================================================
@section(~tag: "llvm-data-layout-properties"){Other Properties}

Alignments are in bytes, and are @rhombus(#false) if the
data layout does not give them.

@doc(
  property (dl :: DataLayout).big_endian :: Boolean
){
  Whether the target is big-endian (@tt{E}).
}

@doc(
  property (dl :: DataLayout).stack_alignment
    :: maybe(Alignment)
){
  The natural alignment of the stack (@tt{S}).
}

@doc(
  property (dl :: DataLayout).legal_int_widths :: List.of(Nat)
  method (dl :: DataLayout).is_legal_int(width :: PosInt)
    :: Boolean
){
  The widths of the target's native integers (@tt{n}), and
  whether a width is one of them.

  LLVM keeps only the low 8 bits of the width of a native
  integer, and so does this library, so that a width of 256
  counts as 0.
}

@doc(
  property (dl :: DataLayout).vectors_element_aligned
    :: Boolean
){
  Whether vectors are aligned like their elements by default
  (@tt{ve}).
}

@doc(
  property (dl :: DataLayout).function_ptr_alignment
    :: maybe(Alignment)
  property (dl :: DataLayout).function_ptr_alignment_kind
    :: FunctionPtrAlignmentKind
  enum FunctionPtrAlignmentKind
  | independent
  | multiple_of_function
){
  The alignment of function pointers (@tt{F}), and whether
  it is independent of that of functions (@tt{Fi}, which is
  also the default) or a multiple of it (@tt{Fn}).
}

@doc(
  property (dl :: DataLayout).mangling :: maybe(Mangling)
  enum Mangling
  | elf
  | goff
  | macho
  | mips
  | win_coff
  | win_coff_x86
  | xcoff
){
  How the target mangles names (@tt{m}), or @rhombus(#false)
  if the data layout does not say. The ways are written as
  follows:
  @table(
    [@elem{Symbol}, @elem{Notation}],
    [@rhombus(#'elf), @tt{e}],
    [@rhombus(#'goff), @tt{l}],
    [@rhombus(#'macho), @tt{o}],
    [@rhombus(#'mips), @tt{m}],
    [@rhombus(#'win_coff), @tt{w}],
    [@rhombus(#'win_coff_x86), @tt{x}],
    [@rhombus(#'xcoff), @tt{a}],
  )
}
