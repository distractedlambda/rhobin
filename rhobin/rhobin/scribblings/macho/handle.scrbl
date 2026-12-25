#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/handle open
      rhobin/macho/visitor open
      rhombus open:
        except: Symbol)

@title(~tag: "macho-handles"){Handles}

@docmodule(~open, rhobin/macho/handle)

A @deftech(~key: "Mach-O handle"){handle} is a small object
that a method of an @rhombus(ObjectBuilder, ~class) returns,
to stand for the thing that the method added to the object.
It can be used only with the builder that it came from.

@doc(
  interface Segment
){
  The @tech(~key: "Mach-O handle"){handle} of a segment
  command.
}

@doc(
  property (seg :: Segment).name :: ImmutableBytes
){
  The segment command's name, which is typically empty in a
  relocatable object.
}

@doc(
  interface Section
){
  The @tech(~key: "Mach-O handle"){handle} of a section.
}

@doc(
  property (sec :: Section).segment_name :: ImmutableBytes
){
  The name of the segment that the section belongs to once
  linked. This is usually not the name of the segment
  command that the section is in.
}

@doc(
  property (sec :: Section).name :: ImmutableBytes
){
  The section's own name.
}

@doc(
  interface Symbol
){
  The @tech(~key: "Mach-O handle"){handle} of an entry of
  the symbol table, which is a symbol or a stab (see
  @rhombus(ObjectVisitor.stab)).
}

@doc(
  property (sym :: Symbol).name :: ImmutableBytes
){
  The entry's name.
}
