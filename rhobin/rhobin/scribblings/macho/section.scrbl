#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/section open
      rhobin/macho/visitor open
      rhombus open)

@title(~tag: "macho-section-properties"){Properties of Sections}

@docmodule(~open, rhobin/macho/section)

These enumerations are for the arguments of the methods that
visit sections (see @secref("macho-sections")).

@doc(
  enum SectionType
  | ~is_a Byte
  | regular
  | zerofill
  | cstring_literals
  | four_byte_literals
  | eight_byte_literals
  | literal_pointers
  | non_lazy_symbol_pointers
  | lazy_symbol_pointers
  | symbol_stubs
  | mod_init_func_pointers
  | mod_term_func_pointers
  | coalesced
  | gb_zerofill
  | interposing
  | sixteen_byte_literals
  | dtrace_dof
  | lazy_dylib_symbol_pointers
  | thread_local_regular
  | thread_local_zerofill
  | thread_local_variables
  | thread_local_variable_pointers
  | thread_local_init_function_pointers
  | init_func_offsets
){
  A section type (the low 8 bits of a section's flags),
  where each enumerated symbol corresponds to the @tt{S_}
  constant of the same name (in uppercase), with the
  exceptions of @rhombus(#'four_byte_literals),
  @rhombus(#'eight_byte_literals), and
  @rhombus(#'sixteen_byte_literals), which correspond to
  @tt{S_4BYTE_LITERALS}, @tt{S_8BYTE_LITERALS}, and
  @tt{S_16BYTE_LITERALS}.
}

@doc(
  enum SectionAttribute
  | ~is_a PosInt
  | loc_reloc
  | ext_reloc
  | some_instructions
  | debug
  | self_modifying_code
  | live_support
  | no_dead_strip
  | strip_static_syms
  | no_toc
  | pure_instructions
){
  A section attribute, where each enumerated symbol
  corresponds to the @tt{S_ATTR_} constant of the same name
  (in uppercase). Other attributes are represented as
  numbers with exactly one bit set, which must be among the
  high 24 bits of the section's flags.
}
