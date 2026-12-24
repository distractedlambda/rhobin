#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/symbol open
      rhobin/elf/visitor open
      rhombus open)

@title(~tag: "elf-symbols"){Symbol Properties}

@docmodule(~open, rhobin/elf/symbol)

These enumerations and annotations are for the arguments of
@rhombus(ObjectVisitor.symbol).

@doc(
  enum SymbolType
  | ~is_a Int.in(0, 15)
  | notype
  | object
  | func
  | section
  | file
  | common
  | tls
  | gnu_ifunc
  enum SymbolBinding
  | ~is_a Int.in(0, 15)
  | local
  | global
  | weak
  | gnu_unique
  enum SymbolVisibility
  | default
  | internal
  | hidden
  | protected
){
  A symbol's type, binding, and visibility, respectively,
  where each enumerated symbol corresponds to the
  @tt{STT_}, @tt{STB_}, or @tt{STV_} constant of the same
  name (in uppercase).
}

@doc(
  class ReservedSection(index :: Int.in(0xFF00, 0xFFFE))
){
  A reserved section index (from @tt{SHN_LORESERVE} through
  @tt{SHN_HIRESERVE}, excluding @tt{SHN_XINDEX}) in place of
  the section that defines a symbol, such as a
  processor-specific index for large or small common
  symbols. The @rhombus(index) cannot be @tt{SHN_ABS}
  (@rhombus(0xFFF1)) or @tt{SHN_COMMON} (@rhombus(0xFFF2)),
  since those are represented by @rhombus(#'absolute) and
  @rhombus(#'common).
}
