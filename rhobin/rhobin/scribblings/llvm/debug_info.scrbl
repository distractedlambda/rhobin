#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/llvm/debug_info open
      rhobin/llvm/decode open
      rhobin/llvm/dwarf open
      rhobin/llvm/function_visitor open
      rhobin/llvm/module_visitor open
      rhombus open)

@title(~tag: "llvm-debug-info"){Debug Information}

@docmodule(~open, rhobin/llvm/debug_info)

Debug information (as produced by @tt{clang -g}) is metadata
in the form of @deftech{specialized nodes}, such as
@tt{!DISubprogram(...)} and @tt{!DILocation(...)}. Each is
visited by the method of the same name in snake case (e.g.,
@rhombus(DebugInfoVisitor.di_subprogram)), whose result
stands for the node, like that of
@rhombus(ModuleVisitor.md_tuple).

The code of a module refers to these nodes in two ways:
@itemlist(
  @item{A global variable or function has a @rhombus("dbg")
  attachment, which is visited by
  @rhombus(ModuleVisitor.attach_metadata).},

  @item{An instruction has a debug location and debug
  records, which @secref("llvm-debug") describes.})

@doc(
  class DebugInfoVisitor():
    nonfinal
){
  The superclass of @rhombus(ModuleVisitor, ~class) that has
  the methods for debug information. A visitor for a module
  extends @rhombus(ModuleVisitor, ~class) rather than this
  class, since @rhombus(decode) requires one.

  Unlike other methods, these check their arguments in every
  visitor, unless it overrides them, which replaces their
  checks as well. Nothing checks that a node refers to nodes
  of the right kinds, which LLVM's verifier (e.g., @tt{opt
  -passes=verify}) reports.
}

@//=============================================================================
@section(~tag: "llvm-debug-info-arguments"){Arguments}

The arguments of each method are the fields of the node in
textual IR, in snake case (e.g., @rhombus(inlined_at) for
@tt{inlinedAt}). Fields that textual IR requires are
positional arguments. The others are keyword arguments,
whose defaults are LLVM's.

The annotation of an argument shows what kind of field it
is:
@itemlist(
  @item{@bold{Metadata}: an argument without an annotation,
  as for @rhombus(ModuleVisitor.md_tuple), with
  @rhombus(#false) for @tt{null}. It is usually a node, but
  some fields (such as @tt{extraData}) can also be
  constants, and some (such as the scopes and base types of
  types) can also be strings, which identify types by their
  @tt{identifier}s.},

  @item{@bold{Sizes, offsets, and bounds}: also without an
  annotation, since they are metadata that can be variables
  or expressions. They can also be integers, which stand for
  @tech{constants} of type @tt{i64}, as in
  @rhombus(~size: 32) for @tt{size: 32}. @rhombus(decode)
  gives such a constant as the result of
  @rhombus(ModuleVisitor.int). The bounds of generic
  subranges are an exception, and cannot be integers.},

  @item{@bold{Strings}: byte strings or strings, where
  @rhombus(#"") means @tt{null}. LLVM keeps such strings
  null rather than empty. The @rhombus(~source) of a file is
  an exception, since it distinguishes an empty file from
  none.},

  @item{@bold{Numbers}: natural numbers of at most 32 bits,
  unless their annotations say otherwise.},

  @item{@bold{DWARF constants}, such as tags: symbols where
  LLVM names them, and otherwise numbers (see
  @secref("llvm-dwarf")).},

  @item{@bold{Flags}: sets of symbols (see
  @secref("llvm-debug-info-enums")).})

Every node is uniqued, unless its @rhombus(~distinct)
argument is @rhombus(#true) (for @tt{distinct
!DI@italic{...}(...)}). Compile units and assignment IDs are
always distinct, and the definition of a subprogram must be.

@//=============================================================================
@section(~tag: "llvm-debug-info-units"){Compile Units and Files}

@doc(
  method (dv :: DebugInfoVisitor).di_compile_unit(
    file,
    ~language: language :: maybe(DwarfLang) = #false,
    ~source_language_name: source_language_name :: maybe(DwarfLName) = #false,
    ~source_language_version: source_language_version :: Int.in(0, 0xFFFFFFFF) = 0,
    ~producer: producer :: Bytes || ReadableString = #"",
    ~is_optimized: is_optimized :: Boolean = #false,
    ~flags: flags :: Bytes || ReadableString = #"",
    ~runtime_version: runtime_version :: Int.in(0, 0xFFFFFFFF) = 0,
    ~split_debug_filename: split_debug_filename :: Bytes || ReadableString = #"",
    ~emission_kind: emission_kind :: DIEmissionKind = #'no_debug,
    ~enums: enums = #false,
    ~retained_types: retained_types = #false,
    ~globals: globals = #false,
    ~imports: imports = #false,
    ~macros: macros = #false,
    ~dwo_id: dwo_id :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~split_debug_inlining: split_debug_inlining :: Boolean = #true,
    ~debug_info_for_profiling: debug_info_for_profiling :: Boolean = #false,
    ~name_table_kind: name_table_kind :: DINameTableKind = #'default,
    ~ranges_base_address: ranges_base_address :: Boolean = #false,
    ~sysroot: sysroot :: Bytes || ReadableString = #"",
    ~sdk: sdk :: Bytes || ReadableString = #"",
    ~dialect: dialect :: maybe(DwarfDialect) = #false
  )
){
  Visits a compile unit (@tt{!DICompileUnit(...)}), which is
  always distinct.

  @itemlist(
    @item{The source language is either an unversioned
    @rhombus(language), such as @rhombus(#'C11), or a
    @rhombus(source_language_name), such as @rhombus(#'C),
    with a @rhombus(source_language_version), as in DWARF 6.
    Exactly one of the @rhombus(language) and the
    @rhombus(source_language_name) is required.},

    @item{The @rhombus(language) must be at most
    @rhombus(0xFFFF), and the
    @rhombus(source_language_version) must be 0 without a
    @rhombus(source_language_name).},

    @item{The @rhombus(enums), @rhombus(retained_types),
    @rhombus(globals), @rhombus(imports), and
    @rhombus(macros) are tuples of the corresponding
    nodes.},

    @item{The @rhombus(flags) are the string of command-line
    flags (not DIFlags).})
}

@doc(
  method (dv :: DebugInfoVisitor).di_file(
    filename :: Bytes || ReadableString,
    directory :: Bytes || ReadableString,
    ~checksum_kind: checksum_kind :: maybe(DIChecksumKind) = #false,
    ~checksum: checksum :: Bytes || ReadableString = #"",
    ~source: source :: maybe(Bytes || ReadableString) = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a source file (@tt{!DIFile(...)}).

  The @rhombus(checksum_kind) and the @rhombus(checksum)
  must be given either both or not at all.

  The @rhombus(source) is the file's contents, as embedded
  with @tt{clang -gembed-source}, where @rhombus(#"") is an
  empty file and @rhombus(#false) is none.
}

@doc(
  method (dv :: DebugInfoVisitor).di_imported_entity(
    tag :: DwarfTag,
    scope,
    ~entity: entity = #false,
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~name: name :: Bytes || ReadableString = #"",
    ~elements: elements = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits an imported entity (@tt{!DIImportedEntity(...)}),
  such as a C++ @tt{using} declaration or directive,
  depending on its @rhombus(tag).
}

@doc(
  method (dv :: DebugInfoVisitor).di_macro(
    type :: DwarfMacinfo,
    name :: Bytes || ReadableString,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~value: value :: Bytes || ReadableString = #"",
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a macro definition or undefinition
  (@tt{!DIMacro(...)}), depending on its @rhombus(type).
}

@doc(
  method (dv :: DebugInfoVisitor).di_macro_file(
    file,
    ~type: type :: DwarfMacinfo = #'start_file,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~nodes: nodes = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits the macros of an included file
  (@tt{!DIMacroFile(...)}), whose @rhombus(nodes) are a
  tuple of them.
}

@//=============================================================================
@section(~tag: "llvm-debug-info-scopes"){Subprograms and Scopes}

@doc(
  method (dv :: DebugInfoVisitor).di_subprogram(
    type,
    ~scope: scope = #false,
    ~name: name :: Bytes || ReadableString = #"",
    ~linkage_name: linkage_name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope_line: scope_line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~containing_type: containing_type = #false,
    ~virtual_index: virtual_index :: Int.in(0, 0xFFFFFFFF) = 0,
    ~this_adjustment: this_adjustment :: Int.in(-0x80000000, 0x7FFFFFFF) = 0,
    ~flags: flags :: Set.of(DIFlag) = Set{},
    ~sp_flags: sp_flags :: Set.of(DISPFlag) = Set{},
    ~unit: unit = #false,
    ~template_params: template_params = #false,
    ~declaration: declaration = #false,
    ~retained_nodes: retained_nodes = #false,
    ~thrown_types: thrown_types = #false,
    ~annotations: annotations = #false,
    ~target_func_name: target_func_name :: Bytes || ReadableString = #"",
    ~key_instructions: key_instructions :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a subprogram, i.e., a function
  (@tt{!DISubprogram(...)}). A definition is attached to the
  function that it describes, as @rhombus("dbg").

  @itemlist(
    @item{The @rhombus(type) is its
    @rhombus(DebugInfoVisitor.di_subroutine_type).},

    @item{The @rhombus(sp_flags) (@tt{spFlags}) are the
    flags that are specific to subprograms. They subsume the
    @tt{isLocal}, @tt{isDefinition}, @tt{isOptimized}, and
    @tt{virtuality} fields that textual IR also accepts.},

    @item{The @rhombus(retained_nodes) are the local
    variables, labels, and the like that it keeps.},

    @item{A definition, whose @rhombus(sp_flags) include
    @rhombus(#'definition), must be @rhombus(distinct), as
    LLVM requires.})
}

@doc(
  method (dv :: DebugInfoVisitor).di_lexical_block(
    scope,
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~column: column :: Int.in(0, 0xFFFF) = 0,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a lexical block (@tt{!DILexicalBlock(...)}).
}

@doc(
  method (dv :: DebugInfoVisitor).di_lexical_block_file(
    scope,
    discriminator :: Int.in(0, 0xFFFFFFFF),
    ~file: file = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a part of a lexical block that is in another file
  or has a discriminator (@tt{!DILexicalBlockFile(...)}).
}

@doc(
  method (dv :: DebugInfoVisitor).di_namespace(
    scope,
    ~name: name :: Bytes || ReadableString = #"",
    ~export_symbols: export_symbols :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a namespace (@tt{!DINamespace(...)}). The
  @rhombus(export_symbols) flag is for an inline namespace.
}

@doc(
  method (dv :: DebugInfoVisitor).di_module(
    scope,
    name :: Bytes || ReadableString,
    ~config_macros: config_macros :: Bytes || ReadableString = #"",
    ~include_path: include_path :: Bytes || ReadableString = #"",
    ~apinotes: apinotes :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~is_decl: is_decl :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a module, as of Clang or Fortran
  (@tt{!DIModule(...)}).
}

@doc(
  method (dv :: DebugInfoVisitor).di_common_block(
    scope,
    ~declaration: declaration = #false,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a Fortran common block (@tt{!DICommonBlock(...)}).
}

@//=============================================================================
@section(~tag: "llvm-debug-info-types"){Types}

@doc(
  method (dv :: DebugInfoVisitor).di_basic_type(
    ~tag: tag :: DwarfTag = #'base_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~data_size: data_size :: Int.in(0, 0xFFFFFFFF) = 0,
    ~encoding: encoding :: DwarfEncoding = 0,
    ~num_extra_inhabitants: num_extra_inhabitants :: Int.in(0, 0xFFFFFFFF) = 0,
    ~flags: flags :: Set.of(DIFlag) = Set{},
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a basic type, such as @tt{int}
  (@tt{!DIBasicType(...)}).
}

@doc(
  method (dv :: DebugInfoVisitor).di_fixed_point_type(
    ~tag: tag :: DwarfTag = #'base_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~encoding: encoding :: DwarfEncoding = 0,
    ~flags: flags :: Set.of(DIFlag) = Set{},
    ~kind: kind :: DIFixedPointKind = #'binary,
    ~factor: factor :: Int.in(-0x80000000, 0x7FFFFFFF) = 0,
    ~numerator: numerator :: Int = 0,
    ~numerator_bits: numerator_bits :: maybe(Int.in(1, 8388608)) = #false,
    ~denominator: denominator :: Int = 0,
    ~denominator_bits: denominator_bits :: maybe(Int.in(1, 8388608)) = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a fixed-point type, as of Ada
  (@tt{!DIFixedPointType(...)}). Its @rhombus(kind)
  determines which arguments give its scale (see
  @rhombus(DIFixedPointKind, ~annot)).

  The @rhombus(numerator) and @rhombus(denominator) are
  integers of a width, as LLVM keeps them (its @tt{APInt}s),
  and the width is part of the node. By default, it is the
  least width that holds the integer as a signed number,
  which is also what @tt{llvm-as} gives it. The integer must
  fit the width, either as a signed or as an unsigned
  number.
}

@doc(
  method (dv :: DebugInfoVisitor).di_string_type(
    ~tag: tag :: DwarfTag = #'string_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~string_length: string_length = #false,
    ~string_length_expression: string_length_expression = #false,
    ~string_location_expression: string_location_expression = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~encoding: encoding :: DwarfEncoding = 0,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a string type, as of Fortran
  (@tt{!DIStringType(...)}).
}

@doc(
  method (dv :: DebugInfoVisitor).di_derived_type(
    tag :: DwarfTag,
    base_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~offset: offset = #false,
    ~flags: flags :: Set.of(DIFlag) = Set{},
    ~extra_data: extra_data = #false,
    ~dwarf_address_space: dwarf_address_space :: maybe(Int.in(0, 0xFFFFFFFF)) = #false,
    ~annotations: annotations = #false,
    ~ptr_auth: ptr_auth :: maybe(DIPtrAuthData) = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a type derived from its @rhombus(base_type)
  (@tt{!DIDerivedType(...)}). Depending on its
  @rhombus(tag), it is a pointer, reference, @tt{typedef},
  qualified type, member, inheritance, or the like.

  The @rhombus(dwarf_address_space), if any, is that of the
  memory that a pointer refers to.

  The @rhombus(ptr_auth) is the pointer-authentication data
  of a type whose @rhombus(tag) is
  @rhombus(#'LLVM_ptrauth_type) (the
  @tt{ptrAuth@italic{...}} fields of textual IR). LLVM keeps
  it @italic{in place of} the alignment, so it is an error
  with another tag, and so is an @rhombus(align) other than
  0 with that tag.
}

@doc(
  method (dv :: DebugInfoVisitor).di_composite_type(
    tag :: DwarfTag,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~base_type: base_type = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~offset: offset = #false,
    ~flags: flags :: Set.of(DIFlag) = Set{},
    ~elements: elements = #false,
    ~runtime_lang: runtime_lang :: DwarfLang = 0,
    ~enum_kind: enum_kind :: maybe(DwarfEnumKind) = #false,
    ~vtable_holder: vtable_holder = #false,
    ~template_params: template_params = #false,
    ~identifier: identifier :: Bytes || ReadableString = #"",
    ~discriminator: discriminator = #false,
    ~data_location: data_location = #false,
    ~associated: associated = #false,
    ~allocated: allocated = #false,
    ~rank: rank = #false,
    ~annotations: annotations = #false,
    ~num_extra_inhabitants: num_extra_inhabitants :: Int.in(0, 0xFFFFFFFF) = 0,
    ~specification: specification = #false,
    ~bit_stride: bit_stride = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a composite type (@tt{!DICompositeType(...)}).
  Depending on its @rhombus(tag), it is a structure, class,
  union, enumeration, array, variant part, or the like.

  The @rhombus(elements) are a tuple of its members,
  enumerators, or subranges.

  The @rhombus(identifier), if any, is a name of the type
  that is unique across a program, such as the mangled name
  of a C++ class. Other nodes can refer to the type by it,
  as a string.
}

@doc(
  method (dv :: DebugInfoVisitor).di_subroutine_type(
    types,
    ~flags: flags :: Set.of(DIFlag) = Set{},
    ~cc: cc :: DwarfCC = 0,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits the type of a subprogram
  (@tt{!DISubroutineType(...)}). The @rhombus(types) are a
  tuple of its result type (or @rhombus(#false) for
  @tt{void}) followed by its parameters' types.
}

@doc(
  method (dv :: DebugInfoVisitor).di_subrange_type(
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~base_type: base_type = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~flags: flags :: Set.of(DIFlag) = Set{},
    ~lower_bound: lower_bound = #false,
    ~upper_bound: upper_bound = #false,
    ~stride: stride = #false,
    ~bias: bias = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a subrange type, as of Ada or Pascal
  (@tt{!DISubrangeType(...)}). Each bound is a variable, an
  expression, or an integer.
}

@//=============================================================================
@section(~tag: "llvm-debug-info-type-parts"){Parts of Types}

@doc(
  method (dv :: DebugInfoVisitor).di_subrange(
    ~count: count = #false,
    ~lower_bound: lower_bound = #false,
    ~upper_bound: upper_bound = #false,
    ~stride: stride = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a subrange of an array type
  (@tt{!DISubrange(...)}). Each bound is a variable, an
  expression, or an integer.
}

@doc(
  method (dv :: DebugInfoVisitor).di_generic_subrange(
    ~count: count = #false,
    ~lower_bound: lower_bound = #false,
    ~upper_bound: upper_bound = #false,
    ~stride: stride = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a subrange of an array type whose bounds are
  variables or expressions, but not integers
  (@tt{!DIGenericSubrange(...)}).
}

@doc(
  method (dv :: DebugInfoVisitor).di_enumerator(
    name :: Bytes || ReadableString,
    value :: Int,
    ~bits: bits :: maybe(Int.in(1, 8388608)) = #false,
    ~is_unsigned: is_unsigned :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits an enumerator of an enumeration
  (@tt{!DIEnumerator(...)}). The @rhombus(value) is an
  integer of a width, as for the numerator of a
  @rhombus(DebugInfoVisitor.di_fixed_point_type). Clang
  gives it the width of the enumeration's underlying type.
}

@doc(
  method (dv :: DebugInfoVisitor).di_template_type_parameter(
    type,
    ~name: name :: Bytes || ReadableString = #"",
    ~defaulted: defaulted :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a template type parameter
  (@tt{!DITemplateTypeParameter(...)}).
}

@doc(
  method (dv :: DebugInfoVisitor).di_template_value_parameter(
    value,
    ~tag: tag :: DwarfTag = #'template_value_parameter,
    ~name: name :: Bytes || ReadableString = #"",
    ~type: type = #false,
    ~defaulted: defaulted :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a template value parameter
  (@tt{!DITemplateValueParameter(...)}). Depending on its
  @rhombus(tag), it can also be a template template
  parameter or a parameter pack.
}

@doc(
  method (dv :: DebugInfoVisitor).di_objc_property(
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~setter: setter :: Bytes || ReadableString = #"",
    ~getter: getter :: Bytes || ReadableString = #"",
    ~attributes: attributes :: Int.in(0, 0xFFFFFFFF) = 0,
    ~type: type = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits an Objective-C property
  (@tt{!DIObjCProperty(...)}).
}

@//=============================================================================
@section(~tag: "llvm-debug-info-variables"){Variables and Labels}

@doc(
  method (dv :: DebugInfoVisitor).di_global_variable(
    ~name: name :: Bytes || ReadableString = #"",
    ~scope: scope = #false,
    ~linkage_name: linkage_name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~type: type = #false,
    ~is_local: is_local :: Boolean = #false,
    ~is_definition: is_definition :: Boolean = #true,
    ~template_params: template_params = #false,
    ~declaration: declaration = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~annotations: annotations = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a global variable (@tt{!DIGlobalVariable(...)}).
}

@doc(
  method (dv :: DebugInfoVisitor).di_global_variable_expression(
    var,
    expr,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits the pairing of a global variable with an expression
  for its value or location
  (@tt{!DIGlobalVariableExpression(...)}). This pairing is
  what a global variable has as its @rhombus("dbg")
  attachment, and what a compile unit lists among its
  @rhombus(globals, ~datum).
}

@doc(
  method (dv :: DebugInfoVisitor).di_local_variable(
    scope,
    ~name: name :: Bytes || ReadableString = #"",
    ~arg: arg :: Int.in(0, 0xFFFF) = 0,
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~type: type = #false,
    ~flags: flags :: Set.of(DIFlag) = Set{},
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~annotations: annotations = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a local variable (@tt{!DILocalVariable(...)}). It
  is the parameter numbered @rhombus(arg) (from 1), unless
  @rhombus(arg) is 0.
}

@doc(
  method (dv :: DebugInfoVisitor).di_label(
    scope,
    name :: Bytes || ReadableString,
    file,
    line :: Int.in(0, 0xFFFFFFFF),
    ~column: column :: Int.in(0, 0xFFFFFFFF) = 0,
    ~is_artificial: is_artificial :: Boolean = #false,
    ~coro_suspend_idx: coro_suspend_idx :: maybe(Int.in(0, 0xFFFFFFFF)) = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a label (@tt{!DILabel(...)}).
}

@//=============================================================================
@section(~tag: "llvm-debug-info-locations"){Locations, Expressions, and Other Nodes}

@doc(
  method (dv :: DebugInfoVisitor).di_location(
    scope,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~column: column :: Int.in(0, 0xFFFF) = 0,
    ~inlined_at: inlined_at = #false,
    ~is_implicit_code: is_implicit_code :: Boolean = #false,
    ~atom_group: atom_group :: Int.in(0, 0x1FFFFFFFFFFFFFFF) = 0,
    ~atom_rank: atom_rank :: Int.in(0, 7) = 0,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a source location within a @rhombus(scope), which
  must be a node (@tt{!DILocation(...)}).

  The @rhombus(inlined_at) is the location into which the
  scope was inlined, if any. The @rhombus(atom_group) and
  @rhombus(atom_rank) are those of ``key instructions''.

  In bitcode, the debug location of an instruction is not
  such a node, and is visited by
  @rhombus(FunctionVisitor.set_debug_loc) instead. The
  @rhombus(inlined_at) of another location and the location
  of a debug record are such nodes.
}

@doc(
  method (dv :: DebugInfoVisitor).di_expression(
    elements :: List.of(Int.in(0, 0xFFFFFFFFFFFFFFFF)) = [],
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a DWARF expression (@tt{!DIExpression(...)}), whose
  @rhombus(elements) are its operations and their operands,
  as numbers. For instance, @tt{!DIExpression(DW_OP_constu,
  42, DW_OP_stack_value)} has the elements
  @rhombus([0x10, 42, 0x9F]).
}

@doc(
  method (dv :: DebugInfoVisitor).di_assign_id()
){
  Visits an assignment ID (@tt{distinct !DIAssignID()}),
  which links stores to the debug records of the assignments
  that they implement. It is attached to the stores, as
  @rhombus("DIAssignID"). It is always distinct, and has no
  fields.
}

@doc(
  method (dv :: DebugInfoVisitor).generic_di_node(
    tag :: DwarfTag,
    ~header: header :: Bytes || ReadableString = #"",
    ~operands: operands :: List = [],
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a node with a DWARF tag but no specialized form
  (@tt{!GenericDINode(...)}), which LLVM reserves for
  experiments. The @rhombus(operands) are metadata.
}

@//=============================================================================
@section(~tag: "llvm-debug-info-enums"){Flags and Other Data}

@doc(
  enum DIFlag
  | ~is_a PosInt
  | private
  | protected
  | public
  | fwd_decl
  | apple_block
  | reserved_bit4
  | virtual
  | artificial
  | explicit
  | prototyped
  | objc_class_complete
  | object_pointer
  | vector
  | static_member
  | lvalue_reference
  | rvalue_reference
  | export_symbols
  | single_inheritance
  | multiple_inheritance
  | virtual_inheritance
  | introduced_virtual
  | bit_field
  | no_return
  | type_pass_by_value
  | type_pass_by_reference
  | enum_class
  | thunk
  | non_trivial
  | big_endian
  | little_endian
  | all_calls_described
  | name_is_simplified
){
  A flag of a node's @tt{flags} (a @tt{DIFlag@italic{...}}
  of textual IR, in snake case). A bit that LLVM does not
  name is a number (its power of two).

  A set of flags that breaks one of these rules is an error:
  @itemlist(
    @item{It has at most one accessibility:
    @rhombus(#'private), @rhombus(#'protected), or
    @rhombus(#'public).},

    @item{It has at most one representation of pointers to
    members: @rhombus(#'single_inheritance),
    @rhombus(#'multiple_inheritance), or
    @rhombus(#'virtual_inheritance).},

    @item{A number in it is a bit that LLVM does not name,
    other than bit 21. Older versions of LLVM used that bit
    for what is now the @rhombus(#'main_subprogram) of
    @rhombus(DISPFlag, ~annot), and LLVM's reader moves it
    there.})

  LLVM's @tt{DIFlagIndirectVirtualBase} is the combination
  of @rhombus(#'fwd_decl) and @rhombus(#'virtual).
}

@doc(
  enum DISPFlag
  | ~is_a PosInt
  | virtual
  | pure_virtual
  | local_to_unit
  | definition
  | optimized
  | pure
  | elemental
  | recursive
  | main_subprogram
  | deleted
  | objc_direct
){
  A flag of a subprogram's @tt{spFlags} (a
  @tt{DISPFlag@italic{...}} of textual IR, in snake case).
  As for @rhombus(DIFlag, ~annot), an unnamed bit is a
  number.
}

@doc(
  enum DIEmissionKind
  | no_debug
  | full_debug
  | line_tables_only
  | debug_directives_only
){
  The kind of debug information that a compile unit emits
  (its @tt{emissionKind}).
}

@doc(
  enum DINameTableKind
  | default
  | gnu
  | none
  | apple
){
  The kind of a compile unit's name table (its
  @tt{nameTableKind}).
}

@doc(
  enum DIChecksumKind
  | md5
  | sha1
  | sha256
){
  The kind of a file's checksum (@tt{CSK_MD5},
  @tt{CSK_SHA1}, or @tt{CSK_SHA256}).
}

@doc(
  enum DIFixedPointKind
  | binary
  | decimal
  | rational
){
  The kind of a fixed-point type, which determines its
  scale:
  @itemlist(
    @item{@rhombus(#'binary): 2 to the power of its
    @rhombus(factor, ~datum);},

    @item{@rhombus(#'decimal): 10 to the power of its
    @rhombus(factor, ~datum); or},

    @item{@rhombus(#'rational): its
    @rhombus(numerator, ~datum) over its
    @rhombus(denominator, ~datum).})
}

@doc(
  class DIPtrAuthData(
    key :: Int.in(0, 15),
    ~is_address_discriminated: is_address_discriminated :: Boolean = #false,
    ~extra_discriminator: extra_discriminator :: Int.in(0, 0xFFFF) = 0,
    ~isa_pointer: isa_pointer :: Boolean = #false,
    ~authenticates_null_values: authenticates_null_values :: Boolean = #false)
){
  The pointer-authentication data of a
  @rhombus(DebugInfoVisitor.di_derived_type), whose fields
  are the @tt{ptrAuth@italic{...}} fields of textual IR.

  The constructor fails with an error if all the fields are
  zero (or @rhombus(#false)), since bitcode represents the
  absence of the data as 0.
}
