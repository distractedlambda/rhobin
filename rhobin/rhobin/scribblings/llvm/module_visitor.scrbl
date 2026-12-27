#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/llvm/attribute open
      rhobin/llvm/builder open
      rhobin/llvm/data_layout open
      rhobin/llvm/debug_info open
      rhobin/llvm/decode open
      rhobin/llvm/function_visitor open
      rhobin/llvm/global open
      rhobin/llvm/handle open
      rhobin/llvm/module_visitor open
      rhobin/llvm/operation open
      rhobin/llvm/text open
      rhobin/llvm/type open
      rhombus open:
        except: Block)

@title(~tag: "llvm-module"){Module Visitors}

@docmodule(~open, rhobin/llvm/module_visitor)

@doc(
  class ModuleVisitor():
    extends DebugInfoVisitor
    nonfinal
){
  A @tech{visitor} for a module. @secref("llvm-visitors")
  describes what its methods have in common.

  The methods for @tech{specialized nodes} of debug
  information are inherited from
  @rhombus(DebugInfoVisitor, ~class).
}

@doc(
  method (mv :: ModuleVisitor).finish()
){
  Visits the end of the module, after everything else. The
  result is also the result of @rhombus(decode).

  A builder or text printer writes the module when this is
  called, and returns @rhombus(#void). If it fails with an
  error here, it may have written part of its output, and it
  cannot be used any further.
}

@//=============================================================================
@section(~tag: "llvm-module-properties"){Module Properties}

A module has none of these properties until they are set,
and @rhombus(decode) does not visit an empty one.

@doc(
  method (mv :: ModuleVisitor).set_source_filename(
    name :: Bytes || ReadableString
  )
){
  Visits the name of the module's source file
  (@tt{source_filename = "@italic{name}"}).

  A @rhombus(ModuleBuilder, ~class) allows only one call,
  and gives the name as
  @rhombus(ModuleBuilder.source_filename).
}

@doc(
  method (mv :: ModuleVisitor).set_triple(triple :: String)
){
  Visits the module's target triple (@tt{target triple =
  "@italic{triple}"}).

  A @rhombus(ModuleBuilder, ~class) allows only one call,
  and gives the triple as @rhombus(ModuleBuilder.triple).
}

@doc(
  method (mv :: ModuleVisitor).set_datalayout(
    datalayout :: DataLayout
  )
){
  Visits the module's data layout (@tt{target datalayout =
  "@italic{...}"}).

  The builders and text printer write it as
  @rhombus(DataLayout.to_layout_string) spells it. Decoding
  and writing a module can therefore change the text of its
  data layout, but not what it means.

  A @rhombus(TextPrinter, ~class) needs the data layout
  before any function or call, whose text depends on the
  program address space that it gives.

  A @rhombus(ModuleBuilder, ~class) allows only one call,
  and gives the data layout as
  @rhombus(ModuleBuilder.datalayout).
}

@doc(
  method (mv :: ModuleVisitor).module_asm(
    asm :: Bytes || ReadableString,
    ~target_cpu: target_cpu :: String = "",
    ~target_features: target_features :: String = ""
  )
){
  Visits a piece of the module's inline assembly (a group of
  @tt{module asm} lines).

  The @rhombus(target_cpu) and @rhombus(target_features) say
  what to assemble it for, where @rhombus("") means those of
  the module. They let a module combine assembly for
  different subtargets, as when LTO links modules that were
  compiled with different options. In textual IR, they are
  written as in @tt{module asm(target_cpu: "cortex-a57",
  target_features: "+crc")}; in bitcode, as the
  @tt{MODULE_CODE_ASM_PROPERTY} records of LLVM 23.

  As LLVM does, a module builder
  @itemlist(
    @item{adds a newline to a piece that does not end with
    one;},

    @item{joins a piece to the previous one if that has the
    same target CPU and features; and},

    @item{ignores an empty piece.})
}

@//=============================================================================
@section(~tag: "llvm-globals"){Global Values}

The methods for global variables, functions, aliases, and
ifuncs have many arguments in common. Most correspond
directly to keywords of textual IR (see
@secref("llvm-global-properties")). The others are as
follows:
@itemlist(
  @item{The @rhombus(~addrspace) is the address space of the
  global value, whose own type is a pointer into it.},

  @item{The @rhombus(~section) is the name of the section
  that holds the global value.},

  @item{The @rhombus(~comdat) is the name of the comdat that
  the global value belongs to, which must have been visited
  before.},

  @item{The @rhombus(~partition) names a partition of the
  program, for a linker (such as LLD) that can split a
  program into a main part and parts that are loaded
  separately. The main one is @rhombus(#"").})

A global value whose linkage is local (@rhombus(#'internal)
or @rhombus(#'private)) must have the visibility and DLL
storage class @rhombus(#'default).

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-global-variables"){Global Variables}

@doc(
  method (mv :: ModuleVisitor).global_variable(
    name :: maybe(Bytes || ReadableString),
    type :: Type,
    ~constant: constant :: Boolean = #false,
    ~linkage: linkage :: Linkage = #'external,
    ~visibility: visibility :: Visibility = #'default,
    ~dll_storage: dll_storage :: DllStorage = #'default,
    ~thread_local: thread_local :: ThreadLocal = #'none,
    ~unnamed_addr: unnamed_addr :: UnnamedAddr = #'none,
    ~externally_initialized: externally_initialized :: Boolean = #false,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~alignment: alignment :: maybe(Alignment) = #false,
    ~section: section :: maybe(Bytes || ReadableString) = #false,
    ~comdat: comdat :: maybe(Bytes || ReadableString) = #false,
    ~dso_local: dso_local :: Boolean = #false,
    ~partition: partition :: Bytes || ReadableString = #"",
    ~sanitizer: sanitizer :: Set.of(SanitizerFlag) = Set{},
    ~code_model: code_model :: maybe(CodeModel) = #false,
    ~attributes: attributes :: Set.of(Attribute) = Set{}
  )
){
  Visits a global variable, which is a declaration unless it
  gets an initializer from
  @rhombus(ModuleVisitor.set_initializer).

  @itemlist(
    @item{The @rhombus(type) is that of the variable's
    value, not of the variable itself, which is a pointer.
    It must be a valid element type of an array: anything
    other than @rhombus(#'void), @rhombus(#'label),
    @rhombus(#'metadata), @rhombus(#'token),
    @rhombus(#'x86_amx), or a
    @rhombus(Type.Function, ~class).},

    @item{The value of a @rhombus(constant) variable never
    changes.},

    @item{The @rhombus(sanitizer) flags control how
    sanitizers treat the variable (see
    @rhombus(SanitizerFlag, ~annot)).},

    @item{The @rhombus(code_model), if any, overrides the
    module's code model for the variable.},

    @item{The @rhombus(attributes) are the variable's own.
    They are usually string attributes, such as those that
    @tt{#pragma clang section} produces (e.g.,
    @rhombus(StringAttr("bss-section", ".bss.mine"))).})
}

@doc(
  method (mv :: ModuleVisitor).set_initializer(
    global :: Value,
    value :: Value
  )
){
  Visits the @tech{constant} that initializes a global
  variable, which must be of the variable's type.
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-functions"){Functions}

@doc(
  method (mv :: ModuleVisitor).function(
    name :: maybe(Bytes || ReadableString),
    type :: Type.Function,
    ~linkage: linkage :: Linkage = #'external,
    ~visibility: visibility :: Visibility = #'default,
    ~dll_storage: dll_storage :: DllStorage = #'default,
    ~cc: cc :: CallingConv = #'ccc,
    ~attributes: attributes :: AttributeList = AttributeList(),
    ~alignment: alignment :: maybe(Alignment) = #false,
    ~preferred_alignment: preferred_alignment :: maybe(Alignment) = #false,
    ~section: section :: maybe(Bytes || ReadableString) = #false,
    ~gc: gc :: maybe(String) = #false,
    ~unnamed_addr: unnamed_addr :: UnnamedAddr = #'none,
    ~comdat: comdat :: maybe(Bytes || ReadableString) = #false,
    ~dso_local: dso_local :: Boolean = #false,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~partition: partition :: Bytes || ReadableString = #""
  )
){
  Visits a function, which is a declaration unless its body
  is visited, too (see @rhombus(ModuleVisitor.define)).
  It can be visited at any time, even during the body of
  another function. See also
  @rhombus(ModuleBuilder.declare_function).

  @itemlist(
    @item{The @rhombus(cc) is the calling convention.},

    @item{The @rhombus(attributes) are those of the
    function, its result, and its parameters.},

    @item{The @rhombus(alignment) (@tt{align}) is a minimum,
    whereas the @rhombus(preferred_alignment)
    (@tt{prefalign}) is a hint. The final alignment is
    generally somewhere between the two.},

    @item{The @rhombus(gc) names the function's garbage
    collector.})
}

@doc(
  method (mv :: ModuleVisitor).define(
    function :: Value,
    ~param_names: param_names :: maybe(List.of(maybe(Bytes || ReadableString))) = #false
  ) :: maybe(FunctionVisitor)
){
  Starts the body of a function, and returns the
  @rhombus(FunctionVisitor, ~class) to visit it with, or
  @rhombus(#false) to skip it. A
  @rhombus(ModuleBuilder, ~class) returns a
  @rhombus(FunctionBuilder, ~class).

  The @rhombus(param_names) name the function's parameters,
  where @rhombus(#false) (for the list, or for an element)
  leaves a parameter unnamed. The list must have exactly one
  element for each parameter.

  A function can be defined only once.
}

@doc(
  method (mv :: ModuleVisitor).set_personality(
    function :: Value,
    value :: Value
  )
){
  Visits the @tech{constant} that is a function's
  exception-handling personality, which is usually another
  function.
}

@doc(
  method (mv :: ModuleVisitor).set_prefix(
    function :: Value,
    value :: Value
  )
  method (mv :: ModuleVisitor).set_prologue(
    function :: Value,
    value :: Value
  )
){
  Visits a @tech{constant} that a code generator emits with
  a function: immediately before its entry point (its
  @tt{prefix} data), or at the start of its body (its
  @tt{prologue} data).
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-aliases"){Aliases and Ifuncs}

@doc(
  method (mv :: ModuleVisitor).alias(
    name :: maybe(Bytes || ReadableString),
    type :: Type,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~linkage: linkage :: Linkage = #'external,
    ~visibility: visibility :: Visibility = #'default,
    ~dll_storage: dll_storage :: DllStorage = #'default,
    ~thread_local: thread_local :: ThreadLocal = #'none,
    ~unnamed_addr: unnamed_addr :: UnnamedAddr = #'none,
    ~dso_local: dso_local :: Boolean = #false,
    ~partition: partition :: Bytes || ReadableString = #""
  )
){
  Visits an alias, which is another name for the address
  that its aliasee computes. The @rhombus(type) is that of
  the value at the address.
}

@doc(
  method (mv :: ModuleVisitor).set_aliasee(
    alias :: Value,
    value :: Value
  )
){
  Visits an alias's aliasee: a @tech{constant} that is
  usually a global value, possibly offset by
  @rhombus(ModuleVisitor.const_gep). It must be a pointer in
  the alias's address space.
}

@doc(
  method (mv :: ModuleVisitor).ifunc(
    name :: maybe(Bytes || ReadableString),
    type :: Type,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~linkage: linkage :: Linkage = #'external,
    ~visibility: visibility :: Visibility = #'default,
    ~dso_local: dso_local :: Boolean = #false,
    ~partition: partition :: Bytes || ReadableString = #""
  )
){
  Visits an ifunc, which is a name for an address that its
  resolver determines at run time. The @rhombus(type) is
  that of the value at the address, usually a function type.

  An ifunc has no DLL storage class, thread-local model, or
  @tt{unnamed_addr}, since bitcode records none for it.
}

@doc(
  method (mv :: ModuleVisitor).set_resolver(
    ifunc :: Value,
    value :: Value
  )
){
  Visits an ifunc's resolver: a @tech{constant}, usually a
  function that returns a pointer, that a dynamic linker
  calls (or, on Mach-O, the first call of the ifunc). It
  must be a pointer in the ifunc's address space.
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-comdats"){Comdats}

@doc(
  method (mv :: ModuleVisitor).comdat(
    name :: Bytes || ReadableString,
    selection :: ComdatSelection = #'any
  )
){
  Visits a comdat, to which global variables and functions
  can belong by its @rhombus(name). The @rhombus(selection)
  determines how a linker chooses among comdats of the same
  name.

  Adding a comdat to a module builder again has no effect,
  but the selection kind must be the same.
}

@//=============================================================================
@section(~tag: "llvm-constants"){Constants}

A @deftech{constant} is a global value or the result of one
of the methods in this section. Any @rhombus(Value, ~annot)
that these methods take must be a constant, and any
@rhombus(Value, ~annot) that an instruction takes can be
one.

LLVM's reader folds some constant expressions (such as an
@tt{add} of two integers, or a @tt{bitcast} to the same
type), and this library does not. As a result, @tt{llvm-dis}
can show simpler constants than the module was built with.

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-constants-simple"){Numbers and Simple Constants}

If the @rhombus(type) of a number is a vector type, the
constant is a ``splat'': a vector whose elements are all
that number.

@doc(
  method (mv :: ModuleVisitor).int(
    type :: Type.Int || Type.Vector,
    value :: Int
  )
){
  Visits an integer.

  The builders and text printer accept any @rhombus(value),
  and take it modulo 2@superscript{@italic{w}}, where
  @italic{w} is the width of the type; so @rhombus(-1) and
  @rhombus(255) are the same @tt{i8}. @rhombus(decode) gives
  the unsigned one.
}

@doc(
  method (mv :: ModuleVisitor).byte(
    type :: Type.Byte || Type.Vector,
    value :: Int
  )
){
  Visits a byte (see @rhombus(Type.Byte, ~class)) whose bits
  are those of an integer, which is treated as for
  @rhombus(ModuleVisitor.int). A byte that holds a pointer
  (in whole or in part) or poison has no constant.
}

@doc(
  method (mv :: ModuleVisitor).float(
    type :: Type.Float || Type.Vector,
    bits :: Nat
  )
){
  Visits a floating-point number, given by its
  @rhombus(bits), which must fit the width of its type. They
  are the bits of the IEEE format, with two exceptions:
  @itemlist(
    @item{for @rhombus(#'x86_fp80), the 80 bits of the x87
    format; and},

    @item{for @rhombus(#'ppc_fp128), the 128 bits of a pair
    of doubles, as LLVM's @tt{APFloat} holds them.})
}

@doc(
  method (mv :: ModuleVisitor).null(type :: Type)
){
  Visits the zero value of a type (@tt{null},
  @tt{zeroinitializer}, @tt{none}, or simply @tt{0}). The
  type must be one of these:
  @itemlist(
    @item{an integer, byte, floating-point, pointer, array,
    or vector type;},

    @item{@rhombus(#'token);},

    @item{a struct type that is not opaque; or},

    @item{a target extension type that has a
    @tt{zeroinitializer} (see
    @rhombus(Type.TargetExt, ~class)).})
}

@doc(
  method (mv :: ModuleVisitor).undef(type :: Type)
  method (mv :: ModuleVisitor).poison(type :: Type)
){
  Visits @tt{undef} or @tt{poison}. The type must not be
  @rhombus(#'void), @rhombus(#'label), @rhombus(#'metadata),
  or a function type.
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-constants-aggregates"){Aggregates and Data}

@doc(
  method (mv :: ModuleVisitor).aggregate(
    type :: Type.Struct || Type.Array || Type.Vector,
    elements :: List.of(Value)
  )
){
  Visits a struct, array, or vector of the
  @rhombus(elements), whose number and types must match the
  @rhombus(type). The type must not be a scalable vector
  type or an opaque struct.
}

@doc(
  method (mv :: ModuleVisitor).data(
    type :: Type.Array || Type.Vector,
    elements :: List.of(Nat)
  )
){
  Visits an array or vector of numbers, more compactly than
  @rhombus(ModuleVisitor.aggregate) does. This corresponds
  to LLVM's @tt{ConstantDataSequential}.

  @itemlist(
    @item{The element type must be an integer or byte type
    of 8, 16, 32, or 64 bits, or @rhombus(#'half),
    @rhombus(#'bfloat), @rhombus(#'float), or
    @rhombus(#'double).},

    @item{The @rhombus(elements) are unsigned integers or
    bits (as for @rhombus(ModuleVisitor.float)), each of
    which must fit the element type.},

    @item{The number of @rhombus(elements) must match the
    @rhombus(type), which must not be a scalable vector
    type.})
}

@doc(
  method (mv :: ModuleVisitor).string(
    bstr :: Bytes || ReadableString
  )
){
  Visits an array of bytes (@tt{c"..."}), of the type
  @tt{[@italic{n} x i8]}, where @italic{n} is the length of
  the @rhombus(bstr). A C string's terminating NUL is part
  of the @rhombus(bstr).

  See also @rhombus(ModuleBuilder.global_string).
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-constants-expressions"){Constant Expressions}

Each of these methods visits a constant expression of the
same operation as an instruction. Only operations that LLVM
23 still has as constant expressions are allowed.

@doc(
  method (mv :: ModuleVisitor).const_cast(
    op :: CastOp,
    value :: Value,
    type :: Type
  )
){
  Visits a cast, as for @rhombus(FunctionVisitor.cast). The
  @rhombus(op) must be @rhombus(#'trunc),
  @rhombus(#'ptrtoint), @rhombus(#'ptrtoaddr),
  @rhombus(#'inttoptr), @rhombus(#'bitcast), or
  @rhombus(#'addrspacecast).
}

@doc(
  method (mv :: ModuleVisitor).const_binary(
    op :: BinaryOp,
    lhs :: Value,
    rhs :: Value,
    ~flags: flags :: Set.of(BinaryFlag) = Set{}
  )
){
  Visits a binary operation, as for
  @rhombus(FunctionVisitor.binary). The @rhombus(op) must be
  @rhombus(#'add), @rhombus(#'sub), or @rhombus(#'xor). The
  first two can have the @rhombus(flags) @rhombus(#'nuw) and
  @rhombus(#'nsw).
}

@doc(
  method (mv :: ModuleVisitor).const_gep(
    source_type :: Type,
    base :: Value,
    indices :: List.of(Value),
    ~flags: flags :: Set.of(GepFlag) = Set{},
    ~inrange: inrange :: maybe(InRange) = #false
  )
){
  Visits an address computation, as for
  @rhombus(FunctionVisitor.gep). The @rhombus(source_type)
  must not be scalable: a scalable vector type or scalable
  target extension type, or a struct or array type that
  contains one.

  With an @rhombus(inrange) (@tt{inrange(@italic{start},
  @italic{end})}), loads and stores through the result, or
  through pointers derived from it, are defined only at
  offsets from the result from the @rhombus(InRange.start)
  (inclusive) to the @rhombus(InRange.end) (exclusive). This
  permits an optimizer to split the global value into which
  the result points. C++ compilers use it for every
  reference to a vtable in optimized code.
}

@doc(
  method (mv :: ModuleVisitor).const_extract_element(
    vec :: Value,
    index :: Value
  )
  method (mv :: ModuleVisitor).const_insert_element(
    vec :: Value,
    value :: Value,
    index :: Value
  )
  method (mv :: ModuleVisitor).const_shuffle_vector(
    v1 :: Value,
    v2 :: Value,
    mask :: List.of(maybe(Nat))
  )
){
  Visits a vector operation, as for
  @rhombus(FunctionVisitor.extract_element),
  @rhombus(FunctionVisitor.insert_element), or
  @rhombus(FunctionVisitor.shuffle_vector). Unlike for the
  instruction, each element of the @rhombus(mask) must be
  less than the total number of elements of @rhombus(v1) and
  @rhombus(v2).

  LLVM folds these expressions where it can, so they mostly
  occur with scalable vectors, whose number of elements is
  unknown. In particular, LLVM represents @tt{splat (i32 1)}
  of the type @tt{<vscale x 4 x i32>} as the following:

  @rhombusblock(
    def t = Type.Vector(4, i32, ~scalable: #true)
    mv.const_shuffle_vector(
      mv.const_insert_element(
        mv.poison(t), mv.int(i32, 1), mv.int(i64, 0)),
      mv.poison(t),
      [0, 0, 0, 0])
  )
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-constants-addresses"){Code and Address Constants}

@doc(
  method (mv :: ModuleVisitor).inline_asm(
    type :: Type.Function,
    asm :: Bytes || ReadableString,
    constraints :: String = "",
    ~side_effects: side_effects :: Boolean = #false,
    ~align_stack: align_stack :: Boolean = #false,
    ~intel_dialect: intel_dialect :: Boolean = #false,
    ~can_throw: can_throw :: Boolean = #false
  )
){
  Visits inline assembly, which can only be the callee of a
  call. The @rhombus(type) is the function type of the call;
  the constant itself is a @tt{ptr}. The @rhombus(asm) is
  the assembly code, and the @rhombus(constraints) are its
  constraint string.

  The flags correspond to keywords of textual IR:
  @table(
    [@elem{Argument}, @elem{Keyword}],
    [@rhombus(~side_effects), @tt{sideeffect}],
    [@rhombus(~align_stack), @tt{alignstack}],
    [@rhombus(~intel_dialect), @tt{inteldialect}],
    [@rhombus(~can_throw), @tt{unwind}],
  )
}

@doc(
  method (mv :: ModuleVisitor).block_address(
    function :: Value,
    block :: Block
  )
){
  Visits the address of a block (@tt{blockaddress(@"@"f,
  %bb)}), which has the type of the @rhombus(function). This
  corresponds to GNU C's @tt{&&label}.

  The @rhombus(block) must be one of the
  @rhombus(function)'s, but not its entry block, which no
  branch can target.

  The address can appear anywhere that another constant can,
  such as in the initializer of a global variable or in a
  different function. Its behavior is defined only as the
  address of a @rhombus(FunctionVisitor.indirect_br) or in a
  comparison with @tt{null}.
}

@doc(
  method (mv :: ModuleVisitor).dso_local_equivalent(
    global :: Value
  )
){
  Visits a function that is equivalent to the
  @rhombus(global) but always defined in the current linkage
  unit (@tt{dso_local_equivalent @"@"f}), as for the
  relative vtables of C++. It has the type of the
  @rhombus(global).

  The @rhombus(global) should be a function or an alias of
  one. LLVM's parser of textual IR checks this, but neither
  its bitcode reader nor its verifier does, and neither does
  a module builder.
}

@doc(
  method (mv :: ModuleVisitor).no_cfi(global :: Value)
){
  Visits a reference to the @rhombus(global) itself
  (@tt{no_cfi @"@"f}), rather than to the jump table that
  control-flow integrity puts in its place. It has the type
  of the @rhombus(global). The @rhombus(global) should be a
  function, but a module builder does not check this.
}

@doc(
  method (mv :: ModuleVisitor).ptr_auth(
    pointer :: Value,
    key :: Int.in(0, 0xFFFFFFFF),
    ~discriminator: discriminator :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~addr_discriminator: addr_discriminator :: maybe(Value) = #false,
    ~deactivation_symbol: deactivation_symbol :: maybe(Value) = #false
  )
){
  Visits a signed pointer, as for pointer authentication on
  AArch64 (@tt{ptrauth (ptr @italic{pointer}, i32
  @italic{key}, i64 @italic{discriminator}, ptr
  @italic{addr_discriminator}, ptr
  @italic{deactivation_symbol})}). It has the type of the
  @rhombus(pointer).

  The @rhombus(deactivation_symbol), unless it is null, is a
  symbol that disables the signing if it is defined, as the
  AArch64 psABI describes.

  The @rhombus(pointer), @rhombus(addr_discriminator), and
  @rhombus(deactivation_symbol) must be pointers, where
  @rhombus(#false) means a null @tt{ptr}.
}

@//=============================================================================
@section(~tag: "llvm-metadata"){Metadata}

A metadata node refers to other metadata. Each piece of
metadata is one of these:
@itemlist(
  @item{a node: the result of a method in this section or in
  @secref("llvm-debug-info");},

  @item{a @tech{constant};},

  @item{a string, as a byte string or a string (which is
  encoded as UTF-8); or},

  @item{@rhombus(#false), for @tt{null}.})

@doc(
  method (mv :: ModuleVisitor).md_tuple(
    elements :: List,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a metadata tuple (@tt{!{ ... }} or @tt{distinct !{
  ... }}), whose @rhombus(elements) are metadata.

  Nodes that are not distinct are @italic{uniqued}: LLVM
  merges those with the same elements, and so does a module
  builder.
}

@doc(
  method (mv :: ModuleVisitor).named_metadata(
    name :: Bytes || ReadableString,
    nodes :: List.of(Metadata)
  )
){
  Visits named metadata (@tt{!@italic{name} = !{ ... }}),
  which is a list of @rhombus(nodes).

  A module builder adds the @rhombus(nodes) to those that
  the @rhombus(name) already has, so each part of a compiler
  can extend, e.g., @tt{llvm.module.flags}.
}

@doc(
  method (mv :: ModuleVisitor).attach_metadata(
    global :: Value,
    kind :: String,
    node :: Metadata
  )
){
  Visits a metadata attachment of a global variable,
  function, or ifunc. (An alias has none.) The
  @rhombus(kind) is written without the @tt{!} of textual
  IR, as in @rhombus("dbg").

  A global value can have several attachments of the same
  kind, whose order is preserved, such as the @tt{!type}
  attachments of a vtable, one for each type that it is
  compatible with. The order of attachments of different
  kinds is not preserved.
}

@doc(
  method (mv :: ModuleVisitor).forward_metadata()
  method (mv :: ModuleVisitor).resolve_metadata(
    forward :: Metadata,
    node :: Metadata
  )
){
  Returns a @tech{forward reference} to a node, or resolves
  one, so that the @rhombus(forward) stands for the
  @rhombus(node). This permits cycles, such as the distinct
  node of a loop's @tt{llvm.loop} metadata, which refers to
  itself:

  @rhombusblock(
    def self = mb.forward_metadata()
    def loop = mb.md_tuple([self, mustprogress], ~distinct: #true)
    mb.resolve_metadata(self, loop)
  )
}
