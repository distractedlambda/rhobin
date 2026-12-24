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
  Decodes an object file, which is either @rhombus(source)
  itself or read from it (until an end-of-file), visits the
  object with the @rhombus(visitor) in the order that
  @secref("elf-order") describes, and returns the result of
  the visitor's @rhombus(ObjectVisitor.finish) method, which
  it calls last. Decoding with an
  @rhombus(ObjectBuilder, ~class) therefore copies an
  object.

  A string table is visited with
  @rhombus(ObjectVisitor.string_table) only if it holds
  section names or a symbol table's symbol names; otherwise,
  it is visited with @rhombus(ObjectVisitor.section), and
  its contents are uninterpreted. The same goes for a
  relocation section, section group, or table of section
  indices with an unusual link or info field.

  If the visitor's @rhombus(ObjectVisitor.relocations)
  returns @rhombus(#false) for a section, as it does by
  default, that section's relocations are not decoded.

  Decoding fails with an error if the input is not a
  well-formed ELF relocatable object file, including when a
  table's entry size is nonstandard, or when a reference to
  a section, symbol, or string is out of range. However,
  decoding tolerates a section alignment that is not a power
  of two, which a builder rejects, and a local symbol that
  follows a non-local one, which a builder moves. Since a
  malformed part of the file may be found only when the
  decoder reaches it, the @rhombus(visitor) may have visited
  other parts by then; a builder, however, writes nothing
  before its @rhombus(ObjectVisitor.finish) method is
  called.

  See @secref("elf-visitors") for an example.
}
