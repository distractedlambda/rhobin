#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/symbol open
      rhobin/macho/visitor open
      rhombus open)

@title(~tag: "macho-symbol-properties"){Properties of Symbols}

@docmodule(~open, rhobin/macho/symbol)

These are for the arguments of the methods that visit
symbols (see @secref("macho-symbols")).

@doc(
  class Alias(name :: Bytes || ReadableString)
){
  In place of the section that defines a symbol, stands for
  the symbol of the given @rhombus(name), which the symbol
  is the same as (@tt{N_INDR}).
}

@doc(
  enum StabType
  | ~is_a Int.in(0x20, 0xFF)
  | gsym
  | fname
  | fun
  | stsym
  | lcsym
  | bnsym
  | pc
  | ast
  | opt
  | rsym
  | sline
  | ensym
  | ssym
  | so
  | oso
  | lib
  | lsym
  | bincl
  | sol
  | params
  | version
  | olevel
  | psym
  | eincl
  | entry
  | lbrac
  | excl
  | rbrac
  | bcomm
  | ecomm
  | ecoml
  | leng
){
  The type of a stab (its entire @tt{n_type}, which always
  has one of the @tt{N_STAB} bits set), as visited by
  @rhombus(ObjectVisitor.stab), where each enumerated symbol
  corresponds to the @tt{N_} constant of the same name (in
  uppercase).
}
