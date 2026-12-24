#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/global open
      rhobin/llvm/module_visitor open
      rhombus open)

@title(~tag: "llvm-global-properties"){Properties of Global Values}

@docmodule(~open, rhobin/llvm/global)

These enumerations and annotations are for the arguments of
the methods that visit global values (see
@secref("llvm-globals")). The calling conventions are also
those of calls, and the alignments also those of memory
accesses.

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
  enum Visibility
  | default
  | hidden
  | protected
  enum DllStorage
  | default
  | dllimport
  | dllexport
  enum ThreadLocal
  | none
  | general
  | localdynamic
  | initialexec
  | localexec
  enum UnnamedAddr
  | none
  | global
  | local
){
  A global value's linkage, visibility, DLL storage class,
  thread-local model (where @rhombus(#'general) corresponds
  to plain @tt{thread_local} in textual IR, and
  @rhombus(#'none) to a variable that is not thread-local),
  and significance of its address (@tt{unnamed_addr} or
  @tt{local_unnamed_addr}), respectively.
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
  A calling convention, where each enumerated symbol is the
  convention's name in textual IR; other conventions are
  represented by their numbers (as in @tt{cc 1023}).
}

@doc(
  annot.macro 'Alignment'
){
  Satisfied by a power of two that is at most
  2@superscript{32}, the largest alignment that LLVM
  supports.
}

@doc(
  enum SanitizerFlag
  | no_sanitize_address
  | no_sanitize_hwaddress
  | sanitize_memtag
  | sanitize_address_dyninit
  enum CodeModel
  | tiny
  | small
  | kernel
  | medium
  | large
){
  The flags of a global variable's sanitizer metadata, and
  the code models that it can have, each named as in textual
  IR (see @rhombus(ModuleVisitor.global_variable)).
}
