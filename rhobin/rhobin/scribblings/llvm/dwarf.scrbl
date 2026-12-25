#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/debug_info open
      rhobin/llvm/dwarf open
      rhombus open)

@title(~tag: "llvm-dwarf"){DWARF Constants}

@docmodule(~open, rhobin/llvm/dwarf)

These enumerations are for the arguments of the methods for
debug information (see @secref("llvm-debug-info")).

Each symbol is the name of a constant without its prefix,
such as @rhombus(#'pointer_type) for
@tt{DW_TAG_pointer_type}, or @rhombus(#'C_plus_plus) for
@tt{DW_LANG_C_plus_plus}. The larger enumerations name the
constants that LLVM 23's @filepath{Dwarf.def} names. Other
constants are represented by their numbers, within the range
of the field that holds them.

@//=============================================================================
@section(~tag: "llvm-dwarf-languages"){Source Languages}

@doc(
  enum DwarfLang
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | C89
  | C
  | Ada83
  | C_plus_plus
  | Cobol74
  | Cobol85
  | Fortran77
  | Fortran90
  | Pascal83
  | Modula2
  | Java
  | C99
  | Ada95
  | Fortran95
  | PLI
  | ObjC
  | ObjC_plus_plus
  | UPC
  | D
  | Python
  | OpenCL
  | Go
  | Modula3
  | Haskell
  | C_plus_plus_03
  | C_plus_plus_11
  | OCaml
  | Rust
  | C11
  | Swift
  | Julia
  | Dylan
  | C_plus_plus_14
  | Fortran03
  | Fortran08
  | RenderScript
  | BLISS
  | Kotlin
  | Zig
  | Crystal
  | C_plus_plus_17
  | C_plus_plus_20
  | C17
  | Fortran18
  | Ada2005
  | Ada2012
  | HIP
  | Assembly
  | C_sharp
  | Mojo
  | GLSL
  | GLSL_ES
  | HLSL
  | OpenCL_CPP
  | CPP_for_OpenCL
  | SYCL
  | Metal
  | Ruby
  | Move
  | Hylo
  | Mips_Assembler
  | GOOGLE_RenderScript
  | BORLAND_Delphi
){
  An unversioned source language (a
  @tt{DW_LANG_@italic{...}}). It is the
  @rhombus(language, ~datum) of a
  @rhombus(DebugInfoVisitor.di_compile_unit), and then at
  most @rhombus(0xFFFF), or the
  @rhombus(runtime_lang, ~datum) of a
  @rhombus(DebugInfoVisitor.di_composite_type).
}

@doc(
  enum DwarfLName
  | ~is_a Int.in(0, 0xFFFF)
  | Ada
  | BLISS
  | C
  | C_plus_plus
  | Cobol
  | Crystal
  | D
  | Dylan
  | Fortran
  | Go
  | Haskell
  | Java
  | Julia
  | Kotlin
  | Modula2
  | Modula3
  | ObjC
  | ObjC_plus_plus
  | OCaml
  | OpenCL_C
  | Pascal
  | PLI
  | Python
  | RenderScript
  | Rust
  | Swift
  | UPC
  | Zig
  | Assembly
  | C_sharp
  | Mojo
  | GLSL
  | GLSL_ES
  | HLSL
  | OpenCL_CPP
  | CPP_for_OpenCL
  | SYCL
  | Ruby
  | Move
  | Hylo
  | HIP
  | Metal
){
  A versioned source-language name (a
  @tt{DW_LNAME_@italic{...}}, as of DWARF 6). It is the
  @rhombus(source_language_name, ~datum) of a
  @rhombus(DebugInfoVisitor.di_compile_unit).
}

@doc(
  enum DwarfDialect
  | simt
  | tile
){
  The dialect of a compile unit's language (a
  @tt{DW_LLVM_LANG_DIALECT_@italic{...}}).
}

@//=============================================================================
@section(~tag: "llvm-dwarf-tags"){Tags}

@doc(
  enum DwarfTag
  | ~is_a Int.in(0, 0xFFFF)
  | null
  | array_type
  | class_type
  | entry_point
  | enumeration_type
  | formal_parameter
  | imported_declaration
  | label
  | lexical_block
  | member
  | pointer_type
  | reference_type
  | compile_unit
  | string_type
  | structure_type
  | subroutine_type
  | typedef
  | union_type
  | unspecified_parameters
  | variant
  | common_block
  | common_inclusion
  | inheritance
  | inlined_subroutine
  | module
  | ptr_to_member_type
  | set_type
  | subrange_type
  | with_stmt
  | access_declaration
  | base_type
  | catch_block
  | const_type
  | constant
  | enumerator
  | file_type
  | friend
  | namelist
  | namelist_item
  | packed_type
  | subprogram
  | template_type_parameter
  | template_value_parameter
  | thrown_type
  | try_block
  | variant_part
  | variable
  | volatile_type
  | dwarf_procedure
  | restrict_type
  | interface_type
  | namespace
  | imported_module
  | unspecified_type
  | partial_unit
  | imported_unit
  | condition
  | shared_type
  | type_unit
  | rvalue_reference_type
  | template_alias
  | coarray_type
  | generic_subrange
  | dynamic_type
  | atomic_type
  | call_site
  | call_site_parameter
  | skeleton_unit
  | immutable_type
  | MIPS_loop
  | format_label
  | function_template
  | class_template
  | GNU_BINCL
  | GNU_EINCL
  | GNU_template_template_param
  | GNU_template_parameter_pack
  | GNU_formal_parameter_pack
  | GNU_call_site
  | GNU_call_site_parameter
  | APPLE_property
  | SUN_function_template
  | SUN_class_template
  | SUN_struct_template
  | SUN_union_template
  | SUN_indirect_inheritance
  | SUN_codeflags
  | SUN_memop_info
  | SUN_omp_child_func
  | SUN_rtti_descriptor
  | SUN_dtor_info
  | SUN_dtor
  | SUN_f90_interface
  | SUN_fortran_vax_structure
  | SUN_hi
  | LLVM_ptrauth_type
  | ALTIUM_circ_type
  | ALTIUM_mwa_circ_type
  | ALTIUM_rev_carry_type
  | ALTIUM_rom
  | LLVM_annotation
  | GHS_namespace
  | GHS_using_namespace
  | GHS_using_declaration
  | GHS_template_templ_param
  | UPC_shared_type
  | UPC_strict_type
  | UPC_relaxed
  | PGI_kanji_type
  | PGI_interface_block
  | BORLAND_property
  | BORLAND_Delphi_string
  | BORLAND_Delphi_dynamic_array
  | BORLAND_Delphi_set
  | BORLAND_Delphi_variant
){
  A tag (a @tt{DW_TAG_@italic{...}}), such as that of a
  type.
}

@//=============================================================================
@section(~tag: "llvm-dwarf-types"){Properties of Types and Macros}

@doc(
  enum DwarfEncoding
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | address
  | boolean
  | complex_float
  | float
  | signed
  | signed_char
  | unsigned
  | unsigned_char
  | imaginary_float
  | packed_decimal
  | numeric_string
  | edited
  | signed_fixed
  | unsigned_fixed
  | decimal_float
  | UTF
  | UCS
  | ASCII
  | HP_complex_float
  | HP_float128
  | HP_complex_float128
  | HP_floathpintel
  | HP_imaginary_float90
  | HP_imaginary_float128
){
  The encoding of a basic type (a @tt{DW_ATE_@italic{...}}).
}

@doc(
  enum DwarfCC
  | ~is_a Int.in(0, 0xFF)
  | normal
  | program
  | nocall
  | pass_by_reference
  | pass_by_value
  | GNU_renesas_sh
  | GNU_borland_fastcall_i386
  | BORLAND_safecall
  | BORLAND_stdcall
  | BORLAND_pascal
  | BORLAND_msfastcall
  | BORLAND_msreturn
  | BORLAND_thiscall
  | BORLAND_fastcall
  | LLVM_vectorcall
  | LLVM_Win64
  | LLVM_X86_64SysV
  | LLVM_AAPCS
  | LLVM_AAPCS_VFP
  | LLVM_IntelOclBicc
  | LLVM_SpirFunction
  | LLVM_DeviceKernel
  | LLVM_Swift
  | LLVM_PreserveMost
  | LLVM_PreserveAll
  | LLVM_X86RegCall
  | LLVM_M68kRTD
  | LLVM_PreserveNone
  | LLVM_RISCVVectorCall
  | LLVM_SwiftTail
  | LLVM_RISCVVLSCall
  | GDB_IBM_OpenCL
){
  The calling convention of a subroutine type (a
  @tt{DW_CC_@italic{...}}).
}

@doc(
  enum DwarfEnumKind
  | ~is_a Int.in(0, 0xFFFFFFFE)
  | Closed
  | Open
){
  The kind of an enumeration, as of Swift (a
  @tt{DW_APPLE_ENUM_KIND_@italic{...}}).
}

@doc(
  enum DwarfMacinfo
  | ~is_a Int.in(0, 0xFFFF)
  | define
  | undef
  | start_file
  | end_file
  | vendor_ext
){
  The type of a macro (a @tt{DW_MACINFO_@italic{...}}).
}
