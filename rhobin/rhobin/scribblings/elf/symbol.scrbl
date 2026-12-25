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
){
  A symbol's type. Each symbol stands for the @tt{STT_}
  constant of the same name, in uppercase.
}

@doc(
  enum SymbolBinding
  | ~is_a Int.in(0, 15)
  | local
  | global
  | weak
  | gnu_unique
){
  A symbol's binding. Each symbol stands for the @tt{STB_}
  constant of the same name, in uppercase.
}

@doc(
  enum SymbolVisibility
  | default
  | internal
  | hidden
  | protected
){
  A symbol's visibility. Each symbol stands for the
  @tt{STV_} constant of the same name, in uppercase.
}

@doc(
  class ReservedSection(index :: Int.in(0xFF00, 0xFFFE))
){
  A reserved section index in place of the section that
  defines a symbol, such as a processor-specific index for
  large or small common symbols. Such an index is from
  @tt{SHN_LORESERVE} through @tt{SHN_HIRESERVE}, excluding
  @tt{SHN_XINDEX}.

  The @rhombus(index) cannot be @tt{SHN_ABS}
  (@rhombus(0xFFF1)) or @tt{SHN_COMMON} (@rhombus(0xFFF2)),
  since @rhombus(#'absolute) and @rhombus(#'common)
  represent those.
}
