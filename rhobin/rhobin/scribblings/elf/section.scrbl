#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/section open
      rhobin/elf/visitor open
      rhombus open)

@title(~tag: "elf-sections"){Section Properties}

@docmodule(~open, rhobin/elf/section)

These enumerations are for the arguments of
@rhombus(ObjectVisitor.section) and the other methods that
visit sections.

@doc(
  enum SectionType
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | null
  | progbits
  | symtab
  | strtab
  | rela
  | hash
  | dynamic
  | note
  | nobits
  | rel
  | shlib
  | dynsym
  | init_array
  | fini_array
  | preinit_array
  | group
  | symtab_shndx
  | relr
  | crel
  | android_rel
  | android_rela
  | llvm_odrtab
  | llvm_linker_options
  | llvm_addrsig
  | llvm_dependent_libraries
  | llvm_sympart
  | llvm_part_ehdr
  | llvm_part_phdr
  | llvm_call_graph_profile
  | llvm_bb_addr_map
  | llvm_offloading
  | llvm_lto
  | llvm_jt_sizes
  | llvm_cfi_jump_table
  | llvm_call_graph
  | android_relr
  | gnu_sframe
  | gnu_attributes
  | gnu_hash
  | gnu_verdef
  | gnu_verneed
  | gnu_versym
){
  A section type (@tt{sh_type}). Each symbol stands for the
  @tt{SHT_} constant of the same name, in uppercase (except
  that ELF writes @tt{SHT_GNU_verdef},
  @tt{SHT_GNU_verneed}, and @tt{SHT_GNU_versym} partly in
  lowercase).

  Processor-specific types (@rhombus(0x70000000) through
  @rhombus(0x7FFFFFFF)), whose meanings vary by machine, are
  numbers.
}

@doc(
  enum SectionFlag
  | ~is_a PosInt
  | write
  | alloc
  | execinstr
  | merge
  | strings
  | info_link
  | link_order
  | os_nonconforming
  | group
  | tls
  | compressed
  | gnu_retain
  | exclude
){
  A section flag (a bit of @tt{sh_flags}). Each symbol
  stands for the @tt{SHF_} constant of the same name, in
  uppercase.

  Other flags, including processor-specific ones, are
  numbers with exactly one bit set.
}
