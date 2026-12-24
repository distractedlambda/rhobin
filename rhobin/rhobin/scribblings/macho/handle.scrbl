#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/handle open
      rhombus open:
        except: Symbol)

@title(~tag: "macho-handles"){Handles}

@docmodule(~open, rhobin/macho/handle)

A @deftech(~key: "Mach-O handle"){handle} is a small object
that a method of an @rhombus(ObjectBuilder, ~class) returns,
to stand for the thing that the method added to the object,
and to pass to other methods of the same builder.

@doc(
  interface Segment
  property (seg :: Segment).name :: ImmutableBytes
  interface Section
  property (sec :: Section).segment_name :: ImmutableBytes
  property (sec :: Section).name :: ImmutableBytes
  interface Symbol
  property (sym :: Symbol).name :: ImmutableBytes
){
  The @tech(~key: "Mach-O handle"){handles} that stand for a
  segment command, for a section, and for an entry of the
  symbol table (including a stab), respectively, along with
  their names. The @rhombus(Section.segment_name) is that of
  the segment that the section belongs to once linked, which
  is usually not the name of the segment command that it is
  in.
}
