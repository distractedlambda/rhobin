#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/symbol open
      rhobin/macho/visitor open
      rhombus open)

@title(~tag: "macho-symbol-properties"){Properties of Symbols}

@docmodule(~open, rhobin/macho/symbol)

This class and enumeration are for the arguments of the
methods that visit symbols (see @secref("macho-symbols")).

@doc(
  class Alias(name :: Bytes || ReadableString)
){
  The target of a symbol that is an alias (@tt{N_INDR}): the
  symbol that has the given @rhombus(name). It takes the
  place of the section that defines the symbol in a call of
  @rhombus(ObjectVisitor.symbol).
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
  The type of a stab, for @rhombus(ObjectVisitor.stab). This
  is its entire @tt{n_type}, which always has one of the
  @tt{N_STAB} bits set.

  Each symbol corresponds to the @tt{N_} constant of the
  same name, in uppercase. Any other type is a number (see
  @secref("macho-open-enums")).
}
