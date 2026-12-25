#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/visitor open
      rhombus open)

@title(~tag: "elf-decoding"){Decoding}

@docmodule(~open, rhobin/elf/decode)

@doc(
  fun decode(
    source :: Bytes || Port.Input,
    visitor :: ObjectVisitor
  )
){
  Decodes an object file, visits the object with the
  @rhombus(visitor), and returns the result of the visitor's
  @rhombus(ObjectVisitor.finish). The file is either
  @rhombus(source) itself or read from it, until an
  end-of-file.

  With an @rhombus(ObjectBuilder, ~class), this copies the
  object (see @secref("elf-copying")). See
  @secref("elf-guide-reading") for an example with another
  visitor, and @secref("elf-order") for the order in which
  things are visited.

  If @rhombus(ObjectVisitor.relocations) returns
  @rhombus(#false) for a section, as it does by default, the
  section's relocations are not decoded.

  Decoding fails with an error if the input is not a
  well-formed ELF relocatable object file. For instance, a
  symbol table or relocation section may have a nonstandard
  entry size, or a reference to a section, symbol, or string
  may be out of range. Two irregularities are tolerated,
  however:
  @itemlist(
    @item{a section alignment that is not a power of two,
    which a builder rejects; and},

    @item{a local symbol that follows a non-local one, which
    a builder moves.})

  The @rhombus(visitor) may have visited other parts by the
  time the decoder reaches a malformed one. A builder,
  however, writes nothing before its
  @rhombus(ObjectVisitor.finish) method is called.
}

@//=============================================================================
@section(~tag: "elf-decoding-raw"){Uninterpreted Sections}

The decoder visits some sections with
@rhombus(ObjectVisitor.section), as uninterpreted bytes,
even though their type is one that has a method of its own:
@itemlist(
  @item{a string table that holds neither the names of
  sections nor those of a symbol table's symbols;},

  @item{a relocation section, section group, or table of
  section indices whose link or info field does not refer to
  what it should;},

  @item{a section group with a nonstandard size or entry
  size; and},

  @item{a relocation section of a MIPS64 object.})

@//=============================================================================
@section(~tag: "elf-unsupported"){Unsupported Features}

Neither the decoder nor the builder supports the following:
@itemlist(
  @item{Files other than relocatable objects (such as
  executables and shared libraries), and program headers.
  The decoder fails with an error for these.},

  @item{MIPS64 relocations, which use a nonstandard layout.
  The decoder does not interpret them, and an
  @rhombus(ObjectBuilder, ~class) rejects
  @rhombus(ObjectVisitor.relocation_section) for a MIPS64
  object.},

  @item{Section-group flags other than @tt{GRP_COMDAT},
  which the decoder drops.},

  @item{Nonzero link, info, and entry-size fields of
  @tt{SHT_NOBITS} sections, which the decoder drops.})
