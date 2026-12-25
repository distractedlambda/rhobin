#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/header open
      rhobin/macho/visitor open
      rhombus open)

@title(~tag: "macho-header-properties"){Properties of Headers}

@docmodule(~open, rhobin/macho/header)

These enumerations are for the arguments of
@rhombus(ObjectVisitor.set_header). See
@secref("macho-open-enums") for those that also allow
numbers.

@doc(
  enum Class
  | macho32
  | macho64
){
  An object's word size, which determines whether its magic
  number is @tt{MH_MAGIC} (@rhombus(#'macho32)) or
  @tt{MH_MAGIC_64} (@rhombus(#'macho64)).
}

@doc(
  enum ByteOrder
  | little
  | big
){
  An object's byte order.
}

@doc(
  enum CpuType
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | vax
  | mc680x0
  | x86
  | x86_64
  | mc98000
  | hppa
  | arm
  | arm64
  | arm64_32
  | mc88000
  | sparc
  | i860
  | powerpc
  | powerpc64
  | riscv
){
  A CPU type (@tt{cputype}). Each symbol corresponds to the
  @tt{CPU_TYPE_} constant of the same name, in uppercase
  (except that Apple writes @tt{CPU_TYPE_MC680x0} with a
  lowercase @tt{x}).
}

@doc(
  enum HeaderFlag
  | ~is_a PosInt
  | noundefs
  | incrlink
  | dyldlink
  | bindatload
  | prebound
  | split_segs
  | lazy_init
  | twolevel
  | force_flat
  | nomultidefs
  | nofixprebinding
  | prebindable
  | allmodsbound
  | subsections_via_symbols
  | canonical
  | weak_defines
  | binds_to_weak
  | allow_stack_execution
  | root_safe
  | setuid_safe
  | no_reexported_dylibs
  | pie
  | dead_strippable_dylib
  | has_tlv_descriptors
  | no_heap_execution
  | app_extension_safe
  | nlist_outofsync_with_dyldinfo
  | sim_support
  | dylib_in_cache
){
  A header flag. Each symbol corresponds to the @tt{MH_}
  constant of the same name, in uppercase. Any other flag is
  a number with exactly one bit set.
}
