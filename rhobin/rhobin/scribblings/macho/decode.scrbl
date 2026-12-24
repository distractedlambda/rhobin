#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/decode open
      rhobin/macho/visitor open
      rhombus open)

@title(~tag: "macho-decoding"){Decoding}

@docmodule(~open, rhobin/macho/decode)

@doc(
  fun decode(
    source :: Bytes || Port.Input,
    visitor :: ObjectVisitor
  )
){
  Decodes an object file, which is either @rhombus(source)
  itself or read from it (until an end-of-file), visits the
  object with the @rhombus(visitor), and returns the result
  of the visitor's @rhombus(ObjectVisitor.finish) method,
  which it calls last. Decoding with an
  @rhombus(ObjectBuilder, ~class) therefore copies an
  object. See @secref("macho-order") for the order in which
  it visits things.

  If the visitor's @rhombus(ObjectVisitor.relocations)
  returns @rhombus(#false) for a section, as it does by
  default, the section's relocations are skipped, and not
  checked other than to be within the file.

  Decoding fails with an error if the input is not a
  well-formed Mach-O relocatable object file, including when
  a load command's size is wrong for its type, when a
  reference to a section, symbol, or string is out of range,
  or when the dynamic symbol table's ranges do not match the
  symbols' kinds (as described for
  @rhombus(ObjectVisitor.dynamic_symbol_table)). Since a
  malformed part of the file may be found only when the
  decoder reaches it, the @rhombus(visitor) may have visited
  other parts by then; an @rhombus(ObjectBuilder, ~class),
  however, writes nothing before its
  @rhombus(ObjectVisitor.finish) method is called.

  In an object whose CPU type is anything other than
  @rhombus(#'x86_64), a relocation whose @tt{r_address} has
  its high bit set is a scattered relocation; x86-64 has no
  scattered relocations, so the bit is instead part of the
  relocation's offset.

  See @secref("macho-visitors") for an example.
}
