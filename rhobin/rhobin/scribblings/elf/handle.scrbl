#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/handle open
      rhombus open:
        except: Symbol)

@title(~tag: "elf-handles"){Handles}

@docmodule(~open, rhobin/elf/handle)

A @deftech(~key: "ELF handle"){handle} is a small object
that a method of an @rhombus(ObjectBuilder, ~class) returns,
to stand for the section or symbol that the method added. It
can be used only with the builder that it came from.

@doc(
  interface Section
){
  The @tech(~key: "ELF handle"){handle} of a section, of any
  kind.
}

@doc(
  property (s :: Section).name :: ImmutableBytes
){
  The section's name.
}

@doc(
  interface Symbol
){
  The @tech(~key: "ELF handle"){handle} of a symbol.
}

@doc(
  property (s :: Symbol).name :: ImmutableBytes
){
  The symbol's name.
}
