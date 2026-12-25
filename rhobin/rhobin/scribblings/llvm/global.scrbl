#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/function_visitor open
      rhobin/llvm/global open
      rhobin/llvm/module_visitor open
      rhombus open)

@title(~tag: "llvm-global-properties"){Properties of Global Values}

@docmodule(~open, rhobin/llvm/global)

These enumerations and annotations are for the arguments of
the methods that visit global values (see
@secref("llvm-globals")). Unless noted otherwise, each
symbol is the keyword of textual IR.

@//=============================================================================
@section(~tag: "llvm-global-linkage"){Linkage and Visibility}

@doc(
  enum Linkage
  | external
  | appending
  | internal
  | extern_weak
  | common
  | private
  | available_externally
  | weak
  | weak_odr
  | linkonce
  | linkonce_odr
){
  A global value's linkage.
}

@doc(
  enum Visibility
  | default
  | hidden
  | protected
){
  A global value's visibility.
}

@doc(
  enum DllStorage
  | default
  | dllimport
  | dllexport
){
  A global value's DLL storage class.
}

@doc(
  enum ComdatSelection
  | any
  | exactmatch
  | largest
  | nodeduplicate
  | samesize
){
  The selection kind of a comdat, which determines how a
  linker chooses among comdats of the same name (see
  @rhombus(ModuleVisitor.comdat)).
}

@//=============================================================================
@section(~tag: "llvm-global-addresses"){Addresses and Storage}

@doc(
  annot.macro 'Alignment'
){
  Satisfied by a power of two that is at most
  2@superscript{32}, the largest alignment that LLVM
  supports. This is also the annotation for the alignments
  of memory accesses.
}

@doc(
  enum UnnamedAddr
  | none
  | global
  | local
){
  Whether the address of a global value is significant:
  always (@rhombus(#'none)), nowhere (@rhombus(#'global),
  for @tt{unnamed_addr}), or not within the module
  (@rhombus(#'local), for @tt{local_unnamed_addr}).
}

@doc(
  enum ThreadLocal
  | none
  | general
  | localdynamic
  | initialexec
  | localexec
){
  A thread-local model, or @rhombus(#'none) for a variable
  that is not thread-local. The model @rhombus(#'general)
  corresponds to plain @tt{thread_local} in textual IR, and
  the others are its arguments, as in
  @tt{thread_local(initialexec)}.
}

@doc(
  enum CodeModel
  | tiny
  | small
  | kernel
  | medium
  | large
){
  The code model of a global variable, as in @tt{code_model
  "large"}.
}

@doc(
  enum SanitizerFlag
  | no_sanitize_address
  | no_sanitize_hwaddress
  | sanitize_memtag
  | sanitize_address_dyninit
){
  A flag of a global variable's sanitizer metadata:
  @itemlist(
    @item{@rhombus(#'no_sanitize_address) exempts it from
    instrumentation by AddressSanitizer.},

    @item{@rhombus(#'no_sanitize_hwaddress) exempts it from
    instrumentation by HWAddressSanitizer.},

    @item{@rhombus(#'sanitize_memtag) subjects it to memory
    tagging.},

    @item{@rhombus(#'sanitize_address_dyninit) marks it as
    dynamically initialized in the sense of C++, so that
    AddressSanitizer checks it for violations of the
    one-definition rule.})
}

@//=============================================================================
@section(~tag: "llvm-calling-conventions"){Calling Conventions}

@doc(
  enum CallingConv
  | ~is_a Int.in(0, 1023)
  | ccc
  | fastcc
  | coldcc
  | ghccc
  | anyregcc
  | preserve_mostcc
  | preserve_allcc
  | swiftcc
  | cxx_fast_tlscc
  | tailcc
  | cfguard_checkcc
  | swifttailcc
  | preserve_nonecc
  | x86_stdcallcc
  | x86_fastcallcc
  | arm_apcscc
  | arm_aapcscc
  | arm_aapcs_vfpcc
  | msp430_intrcc
  | x86_thiscallcc
  | ptx_kernel
  | ptx_device
  | spir_func
  | spir_kernel
  | intel_ocl_bicc
  | x86_64_sysvcc
  | win64cc
  | x86_vectorcallcc
  | hhvmcc
  | hhvm_ccc
  | x86_intrcc
  | avr_intrcc
  | avr_signalcc
  | amdgpu_vs
  | amdgpu_gs
  | amdgpu_ps
  | amdgpu_cs
  | amdgpu_kernel
  | x86_regcallcc
  | amdgpu_hs
  | amdgpu_ls
  | amdgpu_es
  | aarch64_vector_pcs
  | aarch64_sve_vector_pcs
  | amdgpu_gfx
  | aarch64_sme_preservemost_from_x0
  | aarch64_sme_preservemost_from_x2
  | amdgpu_cs_chain
  | amdgpu_cs_chain_preserve
  | m68k_rtdcc
  | graalcc
  | riscv_vector_cc
  | aarch64_sme_preservemost_from_x1
  | amdgpu_gfx_whole_wave
  | cheriot_compartmentcallcc
  | cheriot_compartmentcalleecc
  | cheriot_librarycallcc
){
  The calling convention of a function or call. A convention
  that has no name in textual IR is represented by its
  number (as in @tt{cc 1023}).
}
