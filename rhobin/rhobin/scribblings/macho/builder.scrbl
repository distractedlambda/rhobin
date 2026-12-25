#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/visitor open
      rhombus open)

@title(~tag: "macho-builders"){Builders}

@docmodule(~open, rhobin/macho/builder)

@doc(
  class ObjectBuilder(out :: Port.Output):
    extends ObjectVisitor
    nonfinal
){
  A @tech(~key: "Mach-O visitor"){visitor} that writes an
  object. The methods that it inherits from
  @rhombus(ObjectVisitor, ~class) return
  @tech(~key: "Mach-O handle"){handles} to the segments,
  sections, and symbols that they add.

  @rhombus(ObjectVisitor.finish) writes the object to
  @rhombus(out) and flushes it. Nothing is written before
  then, since the start of the file depends on everything
  else.

  See @secref("macho-guide-writing") and
  @secref("macho-guide-editing") for examples.
}

@doc(
  class RelocationBuilder():
    extends RelocationVisitor
    constructor ~none
){
  A @tech(~key: "Mach-O visitor"){visitor} that adds
  relocations to a section, after those that the section
  already has. The @rhombus(ObjectVisitor.relocations)
  method of an @rhombus(ObjectBuilder, ~class) returns it.

  Its @rhombus(RelocationVisitor.finish) method does
  nothing, and need not be called.
}

@//=============================================================================
@section(~tag: "macho-builder-supplied"){What a Builder Supplies}

Sections, symbols, and relocations get their numbers only
when the object is finished. Sections can therefore be added
to any segment at any time, and a builder can supply what is
tedious for a compiler:
@itemlist(
  @item{@bold{Symbol table commands.} If there are symbols,
  but @rhombus(ObjectVisitor.symbol_table) has not been
  called, the command for the symbol table is added after
  all others, and so is the one for the dynamic symbol
  table, unless
  @rhombus(ObjectVisitor.dynamic_symbol_table) has been
  called. The latter is also added if a section has indirect
  symbols.},

  @item{@bold{The order of symbols.} If there is a dynamic
  symbol table, symbols are put in the order that it needs
  (see @rhombus(ObjectVisitor.dynamic_symbol_table)), unless
  their order is already a suitable one, as it is when
  decoding. Otherwise, they stay in the order in which they
  were added.},

  @item{@bold{The string table}, which is made from the
  names of the symbols. Each distinct name is stored only
  once, and a name that is a suffix of another shares its
  storage.},

  @item{@bold{Fields that follow from others}, such as file
  offsets, sizes, counts, the extent of each segment, the
  ranges of the dynamic symbol table, and each section's
  index into the indirect symbol table.})

@//=============================================================================
@section(~tag: "macho-builder-layout"){File Layout}

The result is deterministic. The file consists of these
parts, in order:
@itemlist(
  ~style: #'ordered,
  @item{the Mach-O header and the load commands;},

  @item{the contents of each section, aligned as specified,
  up to the size of a pointer;},

  @item{the relocations of each section;},

  @item{the data of each command that
  @rhombus(ObjectVisitor.link_edit_data) added;},

  @item{the indirect symbol table;},

  @item{the symbol table; and},

  @item{the string table.})

@//=============================================================================
@section(~tag: "macho-builder-checks"){Checks}

A method fails with an error if its arguments do not suit
Mach-O; for instance, if
@itemlist(
  @item{a handle belongs to another object;},

  @item{a value does not fit in its field, which may depend
  on whether the object is a 32-bit or 64-bit one;},

  @item{a name contains a NUL character, or that of a
  section or segment is longer than 16 bytes; or},

  @item{it adds something before the header, or after the
  object is finished.})

A call that fails adds nothing.

@rhombus(ObjectVisitor.finish) fails with an error, and
writes nothing, if
@itemlist(
  @item{a section of symbol pointers or stubs lacks indirect
  symbols (see
  @rhombus(ObjectVisitor.set_indirect_symbols));},

  @item{a symbol is defined in a section after the first
  255;},

  @item{a relocation refers to a symbol or section whose
  number does not fit in 24 bits;},

  @item{the addresses of a segment's sections extend past
  the end of the address space;},

  @item{the file would be larger than 4 GiB; or},

  @item{the header has not been set, or the object is
  already finished.})
