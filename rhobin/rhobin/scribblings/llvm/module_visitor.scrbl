#lang rhombus/scribble/manual

@(import:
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
  A @tech{visitor} for a module, whose methods this section
  describes, other than those for @tech{specialized nodes}
  of debug information, which it inherits from
  @rhombus(DebugInfoVisitor, ~class). Each does nothing and
  returns @rhombus(#false) by default, except that the
  inherited methods check their arguments, and that
  @rhombus(ModuleVisitor.finish) returns @rhombus(#void).

  The annotations that are shown for the arguments of a
  method are those that the builders and the text printer
  require, and those of the arguments that @rhombus(decode)
  passes; other than for specialized nodes, the methods of
  @rhombus(ModuleVisitor, ~class) and
  @rhombus(FunctionVisitor, ~class) themselves accept
  anything. The annotations @rhombus(Value, ~annot),
  @rhombus(Metadata, ~annot), and @rhombus(Block, ~annot)
  are meant for the builders and text printer: they are for
  the arguments that other methods returned, which another
  visitor receives in the form that it chose. In contrast to
  the builders' checks, the errors described for a method
  are only those of the builders, unless noted otherwise.
}

@doc(
  method (mv :: ModuleVisitor).finish()
){
  Visits the end of the module, after everything else. The
  builder and the text printer write the module when this is
  called, and return @rhombus(#void); @rhombus(decode)
  returns whatever this method does.

  If the builder or text printer fails with an error here,
  it may have written part of its output, and it cannot be
  used any further.
}

@doc(
  method (mv :: ModuleVisitor).set_source_filename(
    name :: Bytes || ReadableString
  )
  method (mv :: ModuleVisitor).set_triple(triple :: String)
  method (mv :: ModuleVisitor).set_datalayout(
    datalayout :: DataLayout
  )
){
  Visits the module's source file name, target triple, or
  data layout, respectively. A module has none until it is
  set, and @rhombus(decode) does not visit an empty one.

  A data layout is written as
  @rhombus(DataLayout.to_layout_string) spells it, so that
  decoding and writing a module can change the text of its
  data layout, but not what it means.

  Since the text of functions and calls depends on the
  program address space that the data layout gives, a
  @rhombus(TextPrinter, ~class) needs the data layout before
  any of them.
}

@doc(
  method (mv :: ModuleVisitor).module_asm(
    asm :: Bytes || ReadableString,
    ~target_cpu: target_cpu :: String = "",
    ~target_features: target_features :: String = ""
  )
){
  Visits a piece of the module's inline assembly (a group of
  @tt{module asm} lines in textual IR), and the target CPU
  and target features for which to assemble it, where
  @rhombus("") means those of the module. The latter
  correspond to the properties of textual IR, as in
  @tt{module asm(target_cpu: "cortex-a57", target_features:
  "+crc")}, which LLVM 23 writes as
  @tt{MODULE_CODE_ASM_PROPERTY} records; they let a module
  combine assembly written for different subtargets (e.g.,
  when LTO links modules compiled with different options).

  A module builder adds a newline to a piece that does not
  end with one, joins it to the previous piece if that has
  the same target CPU and features, and ignores an empty
  piece, as LLVM does.
}

@doc(
  method (mv :: ModuleVisitor).comdat(
    name :: Bytes || ReadableString,
    selection :: ComdatSelection = #'any
  )
){
  Visits a comdat, which global variables and functions can
  belong to (by its @rhombus(name)), and its selection kind,
  which determines how a linker chooses among comdats of the
  same name. Adding a comdat to a module builder again has
  no effect, but it is an error if the selection kind
  differs.
}

@//=============================================================================
@section(~tag: "llvm-globals"){Global Values}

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
  method (mv :: ModuleVisitor).set_initializer(
    global :: Value,
    value :: Value
  )
){
  Visits a global variable, and the @tech{constant} that
  initializes it. A variable without an initializer is a
  declaration.

  The @rhombus(type) is the type of the variable's value,
  rather than of the variable itself, which is a pointer in
  the @rhombus(addrspace); the @rhombus(type) must be a
  valid element type of an array (i.e., anything other than
  @rhombus(#'void), @rhombus(#'label), @rhombus(#'metadata),
  @rhombus(#'token), @rhombus(#'x86_amx), or a
  @rhombus(Type.Function, ~class)), and the initializer must
  be of that type. A @rhombus(constant) variable is one
  whose value never changes. The @rhombus(section) refers to
  a section by name, and the @rhombus(comdat) to a comdat,
  which must have been visited before. The other arguments
  correspond directly to the keywords of textual IR (such as
  @tt{thread_local(initialexec)} or
  @tt{externally_initialized}), and moreover:
  @itemlist(
    @item{The @rhombus(partition) names the partition of the
    program (in the sense of a linker that splits a program
    into a main part and parts that are loaded separately,
    as LLD can) to which the variable belongs, where
    @rhombus(#"") means the main one; this is @tt{partition
    "@italic{name}"} in textual IR.},

    @item{The @rhombus(sanitizer) flags exempt the variable
    from instrumentation by AddressSanitizer
    (@rhombus(#'no_sanitize_address)) or HWAddressSanitizer
    (@rhombus(#'no_sanitize_hwaddress)), subject it to
    memory tagging (@rhombus(#'sanitize_memtag)), or mark it
    as dynamically initialized in the sense of C++, so that
    AddressSanitizer checks it for violations of the
    one-definition rule
    (@rhombus(#'sanitize_address_dyninit)).},

    @item{The @rhombus(code_model), unless it is
    @rhombus(#false), overrides the code model of the module
    for the variable (as @tt{code_model "large"} does).},

    @item{The @rhombus(attributes) are the variable's own
    attributes (as @tt{#0} refers to in textual IR), which
    are usually string attributes, such as those that
    @tt{#pragma clang section} produces (e.g.,
    @rhombus(StringAttr("bss-section", ".bss.mine"))).})

  A global value of any kind whose linkage is local (i.e.,
  @rhombus(#'internal) or @rhombus(#'private)) cannot have a
  visibility or DLL storage class other than
  @rhombus(#'default).
}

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
  method (mv :: ModuleVisitor).set_personality(
    function :: Value,
    value :: Value
  )
  method (mv :: ModuleVisitor).set_prefix(
    function :: Value,
    value :: Value
  )
  method (mv :: ModuleVisitor).set_prologue(
    function :: Value,
    value :: Value
  )
){
  Visits a function, which is a declaration unless its body
  is visited, too (see @rhombus(ModuleVisitor.define)); and
  the @tech{constants} that belong to it.

  The @rhombus(cc) is the function's calling convention, and
  the @rhombus(attributes) are the attributes of the
  function, its result, and its parameters. The @rhombus(gc)
  names the function's garbage collector. The
  @rhombus(section), @rhombus(comdat), and
  @rhombus(partition) are as for
  @rhombus(ModuleVisitor.global_variable), and the other
  arguments correspond directly to the keywords of textual
  IR. In particular, the @rhombus(preferred_alignment)
  (@tt{prefalign}) is a hint for the function's alignment,
  in contrast to the @rhombus(alignment) (@tt{align}), which
  is a minimum; the function's final alignment is generally
  somewhere between the two.

  The personality is the function's exception-handling
  personality (usually another function). The prefix data
  and prologue data (@tt{prefix} and @tt{prologue} in
  textual IR) are constants that a code generator emits
  immediately before the function's entry point and at the
  start of its body, respectively.
}

@doc(
  method (mv :: ModuleVisitor).define(
    function :: Value,
    ~param_names: param_names :: maybe(List.of(maybe(Bytes || ReadableString))) = #false
  ) :: maybe(FunctionVisitor)
){
  Starts the body of a function, returning the
  @rhombus(FunctionVisitor, ~class) to visit it with, or
  @rhombus(#false) if the visitor is not interested in it.
  The result of a @rhombus(ModuleBuilder, ~class) is a
  @rhombus(FunctionBuilder, ~class).

  The @rhombus(param_names) name the function's parameters,
  where @rhombus(#false) (for the list, or for one of its
  elements) leaves a parameter unnamed. The list must have
  exactly one element for each parameter, and a function can
  be defined only once.
}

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
  method (mv :: ModuleVisitor).set_aliasee(
    alias :: Value,
    value :: Value
  )
){
  Visits an alias, which is another name for the address
  that its aliasee computes, and that aliasee, a
  @tech{constant} (usually a global value, possibly offset
  by @rhombus(ModuleVisitor.const_gep)). The @rhombus(type)
  is the type of the value at that address, and the aliasee
  must be of type @tt{ptr} in the @rhombus(addrspace). The
  other arguments are as for
  @rhombus(ModuleVisitor.global_variable).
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
  method (mv :: ModuleVisitor).set_resolver(
    ifunc :: Value,
    value :: Value
  )
){
  Visits an ifunc, which is a name for an address that a
  dynamic linker (or, on Mach-O, the first call) determines
  at run time by calling the ifunc's resolver, and that
  resolver, a @tech{constant} (usually a function that
  returns a pointer). The @rhombus(type) is the type of the
  value at that address (usually a function type), and the
  resolver must be of type @tt{ptr} in the
  @rhombus(addrspace). The other arguments are as for
  @rhombus(ModuleVisitor.global_variable).

  Bitcode records no DLL storage class, thread-local model,
  or @tt{unnamed_addr} for an ifunc, so it has none.
}

@doc(
  method (mv :: ModuleVisitor).attach_metadata(
    global :: Value,
    kind :: String,
    node :: Metadata
  )
){
  Visits a metadata attachment of a global variable,
  function, or ifunc, whose @rhombus(kind) is written
  without the @tt{!} of textual IR (e.g., @rhombus("dbg")).
  A global value can have several attachments of the same
  kind (such as the @tt{!type} attachments of a vtable, one
  for each type that it is compatible with), whose order is
  preserved; the order of attachments of different kinds is
  not. An alias has no attachments.
}

@//=============================================================================
@section(~tag: "llvm-constants"){Constants}

A @deftech{constant} is a global value or the result of one
of the methods in this section. Where one of these methods
or @rhombus(ModuleVisitor.set_initializer) (and the like)
takes a @rhombus(Value, ~annot), it must be a constant; and
anywhere that an instruction takes a
@rhombus(Value, ~annot), it can be one.

@margin_note{LLVM's reader folds some constant expressions
as it reads them (such as an @tt{add} of two integer
constants, or a @tt{bitcast} to the same type), and this
library does not; @tt{llvm-dis} can therefore show a module
written by this library with simpler constants than it was
built with.}

@doc(
  method (mv :: ModuleVisitor).int(
    type :: Type.Int || Type.Vector,
    value :: Int
  )
  method (mv :: ModuleVisitor).byte(
    type :: Type.Byte || Type.Vector,
    value :: Int
  )
  method (mv :: ModuleVisitor).float(
    type :: Type.Float || Type.Vector,
    bits :: Nat
  )
){
  Visits an integer, a byte (see @rhombus(Type.Byte, ~class))
  whose bits are those of an integer, or a floating-point
  number, respectively; or, if the @rhombus(type) is a
  vector of such a type, a vector whose elements are all
  that number (a ``splat'').

  The builders and text printer accept any @rhombus(value),
  which they take modulo 2@superscript{@italic{w}} (where
  @italic{w} is the width of the type), so that @rhombus(-1)
  and @rhombus(255) are the same @tt{i8}; @rhombus(decode)
  gives the unsigned one. A byte that holds a pointer (in
  whole or in part) or poison has no constant.

  A floating-point number is given by its @rhombus(bits),
  which must fit the width of its type. The bits are those
  of the IEEE format, except for @rhombus(#'x86_fp80), whose
  80 bits are those of the x87 format, and
  @rhombus(#'ppc_fp128), whose 128 bits are those of a pair
  of doubles (as LLVM's @tt{APFloat} holds them).
}

@doc(
  method (mv :: ModuleVisitor).null(type :: Type)
  method (mv :: ModuleVisitor).undef(type :: Type)
  method (mv :: ModuleVisitor).poison(type :: Type)
){
  Visits the zero value of a type (@tt{null},
  @tt{zeroinitializer}, @tt{none}, or simply @tt{0}),
  @tt{undef}, or @tt{poison}, respectively.

  A type has a zero value if it is an integer, byte,
  floating-point, pointer, array, vector, or
  @rhombus(#'token) type, a struct type that is not opaque,
  or a target extension type that has a @tt{zeroinitializer}
  (as described for @rhombus(Type.TargetExt, ~class)). The
  type of @tt{undef} or @tt{poison} cannot be
  @rhombus(#'void), @rhombus(#'label), @rhombus(#'metadata),
  or a function type.
}

@doc(
  method (mv :: ModuleVisitor).aggregate(
    type :: Type.Struct || Type.Array || Type.Vector,
    elements :: List.of(Value)
  )
){
  Visits a struct, array, or vector of the
  @rhombus(elements), each of which must be of the
  corresponding element type of the @rhombus(type). The
  number of @rhombus(elements) must match the
  @rhombus(type), which cannot be a scalable vector type or
  an opaque struct.
}

@doc(
  method (mv :: ModuleVisitor).data(
    type :: Type.Array || Type.Vector,
    elements :: List.of(Nat)
  )
  method (mv :: ModuleVisitor).string(
    bstr :: Bytes || ReadableString
  )
){
  Visits an array or vector of numbers, more compactly than
  with @rhombus(ModuleVisitor.aggregate).

  The @rhombus(elements) of @rhombus(ModuleVisitor.data) are
  given as unsigned integers or bits (as for
  @rhombus(ModuleVisitor.int), @rhombus(ModuleVisitor.byte),
  and @rhombus(ModuleVisitor.float)), each of which must fit
  the element type; this corresponds to LLVM's
  @tt{ConstantDataSequential}. The element type must be an
  integer or byte type of 8, 16, 32, or 64 bits, or
  @rhombus(#'half), @rhombus(#'bfloat), @rhombus(#'float),
  or @rhombus(#'double). The number of @rhombus(elements)
  must match the @rhombus(type), which cannot be a scalable
  vector type.

  The @rhombus(ModuleVisitor.string) method visits an array
  of the type @tt{[@italic{n} x i8]} (where @italic{n} is
  the length of @rhombus(bstr)), which corresponds to
  @tt{c"..."} in textual IR. A C string's terminating NUL is
  part of the @rhombus(bstr). See also
  @rhombus(ModuleBuilder.global_string).
}

@doc(
  method (mv :: ModuleVisitor).const_cast(
    op :: CastOp,
    value :: Value,
    type :: Type
  )
  method (mv :: ModuleVisitor).const_binary(
    op :: BinaryOp,
    lhs :: Value,
    rhs :: Value,
    ~flags: flags :: Set.of(BinaryFlag) = Set{}
  )
){
  Visits a constant expression of a cast or binary
  operation, as for the instructions
  @rhombus(FunctionVisitor.cast) and
  @rhombus(FunctionVisitor.binary) (without fast-math
  flags).

  The @rhombus(op) must be one that LLVM 23 still has as a
  constant expression: for a cast, @rhombus(#'trunc),
  @rhombus(#'ptrtoint), @rhombus(#'ptrtoaddr),
  @rhombus(#'inttoptr), @rhombus(#'bitcast), or
  @rhombus(#'addrspacecast); and for a binary operation,
  @rhombus(#'add), @rhombus(#'sub), or @rhombus(#'xor),
  where only the first two can have @rhombus(flags)
  (@rhombus(#'nuw) or @rhombus(#'nsw)).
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
  Visits a constant expression of an address computation, as
  for the instruction @rhombus(FunctionVisitor.gep). LLVM 23
  has no constant expressions of GEPs whose
  @rhombus(source_type) is scalable (i.e., a scalable vector
  type or scalable target extension type, or a struct or
  array type that contains one).

  The @rhombus(inrange), if any, corresponds to
  @tt{inrange(@italic{start}, @italic{end})} in textual IR:
  loads and stores through the result (or through pointers
  derived from it) are defined only at offsets from the
  result from the @rhombus(InRange.start) (inclusive) to the
  @rhombus(InRange.end) (exclusive). This permits an
  optimizer to split the global value into which the result
  points, and C++ compilers accordingly use it for every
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
  Visits a constant expression of a vector operation, as for
  the instructions
  @rhombus(FunctionVisitor.extract_element),
  @rhombus(FunctionVisitor.insert_element), and
  @rhombus(FunctionVisitor.shuffle_vector), except that each
  element of the @rhombus(mask) must be less than the total
  number of elements of @rhombus(v1) and @rhombus(v2).

  LLVM folds these expressions where it can, and so they
  mostly occur with scalable vectors, whose number of
  elements is unknown. In particular, LLVM represents
  @tt{splat (i32 1)} of the type @tt{<vscale x 4 x i32>} as
  the following:

  @rhombusblock(
    def t = Type.Vector(4, i32, ~scalable: #true)
    mv.const_shuffle_vector(
      mv.const_insert_element(
        mv.poison(t), mv.int(i32, 1), mv.int(i64, 0)),
      mv.poison(t),
      [0, 0, 0, 0])
  )
}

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
  call, and which has the type @tt{ptr}. The @rhombus(type)
  is the function type of the call, and the @rhombus(asm)
  and @rhombus(constraints) are the assembly code and the
  constraint string; the flags correspond to the keywords
  @tt{sideeffect}, @tt{alignstack}, @tt{inteldialect}, and
  @tt{unwind} of textual IR, respectively.
}

@doc(
  method (mv :: ModuleVisitor).block_address(
    function :: Value,
    block :: Block
  )
){
  Visits the address of a @rhombus(block) of the
  @rhombus(function) (@tt{blockaddress(@"@"f, %bb)} in
  textual IR), which has the type of the @rhombus(function).
  This corresponds to GNU C's @tt{&&label}; its behavior is
  defined only as the address of a
  @rhombus(FunctionVisitor.indirect_br) or in a comparison
  with @tt{null}.

  The @rhombus(block) must be one of the
  @rhombus(function)'s, but not its entry block (which no
  branch can target). The address can appear anywhere that
  another constant can, such as in the initializer of a
  global variable or in a different function from the one
  that it refers to.
}

@doc(
  method (mv :: ModuleVisitor).dso_local_equivalent(
    global :: Value
  )
  method (mv :: ModuleVisitor).no_cfi(global :: Value)
){
  Visits a function that is equivalent to the
  @rhombus(global) but always defined in the current linkage
  unit (@tt{dso_local_equivalent @"@"f} in textual IR), as
  for the relative vtables of C++; or a reference to the
  @rhombus(global) itself, rather than to the jump table
  that control-flow integrity puts in its place (@tt{no_cfi
  @"@"f}), respectively. Each has the type of the
  @rhombus(global).

  The @rhombus(global) should be a function (or, for
  @tt{dso_local_equivalent}, an alias of one); LLVM's parser
  of textual IR checks this for @tt{dso_local_equivalent},
  but neither its bitcode reader nor its verifier does, and
  neither does a module builder.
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
  Visits the @rhombus(pointer) signed with the @rhombus(key)
  (an @tt{i32} in textual IR), the integer
  @rhombus(discriminator) (an @tt{i64}), and the
  @rhombus(addr_discriminator), as for pointer
  authentication on AArch64; this corresponds to @tt{ptrauth
  (ptr @italic{pointer}, i32 @italic{key}, i64
  @italic{discriminator}, ptr @italic{addr_discriminator},
  ptr @italic{deactivation_symbol})}, and has the type of
  the @rhombus(pointer). The @rhombus(deactivation_symbol),
  unless it is null, is a symbol that disables the signing
  if it is defined (as the AArch64 psABI describes).

  The @rhombus(pointer), @rhombus(addr_discriminator), and
  @rhombus(deactivation_symbol) must be pointers, where
  @rhombus(#false) means a null @tt{ptr}.
}

@//=============================================================================
@section(~tag: "llvm-metadata"){Metadata}

A metadata node refers to other metadata, each piece of
which is a node (the result of one of the methods in this
section or in @secref("llvm-debug-info")), a @tech{constant}
(as metadata), a string (a byte string, or a string that is
encoded as UTF-8), or @rhombus(#false) for @tt{null}.

@doc(
  method (mv :: ModuleVisitor).md_tuple(
    elements :: List,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a metadata tuple (@tt{!{ ... }}, or @tt{distinct !{
  ... }} when @rhombus(distinct)), whose @rhombus(elements)
  are metadata, as described above.

  LLVM merges uniqued (i.e., non-distinct) nodes with the
  same elements, and so does a module builder.
}

@doc(
  method (mv :: ModuleVisitor).named_metadata(
    name :: Bytes || ReadableString,
    nodes :: List.of(Metadata)
  )
){
  Visits named metadata (@tt{!@italic{name} = !{ ... }}),
  which is a list of @rhombus(nodes). A module builder adds
  the @rhombus(nodes) to those that the @rhombus(name)
  already has, so that each part of a compiler can extend,
  e.g., @tt{llvm.module.flags}.
}

@doc(
  method (mv :: ModuleVisitor).forward_metadata()
  method (mv :: ModuleVisitor).resolve_metadata(
    forward :: Metadata,
    node :: Metadata
  )
){
  Returns a @tech{forward reference} to a node, or resolves
  one, respectively; the @rhombus(forward) then stands for
  the @rhombus(node). This permits cycles, such as the
  distinct node of a loop's @tt{llvm.loop} metadata, which
  refers to itself:

  @rhombusblock(
    def self = mb.forward_metadata()
    def loop = mb.md_tuple([self, mustprogress], ~distinct: #true)
    mb.resolve_metadata(self, loop)
  )
}
