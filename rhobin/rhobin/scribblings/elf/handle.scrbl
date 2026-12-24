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
to stand for the section or symbol that the method added,
and to pass to other methods of the same builder.

@doc(
  interface Section
  property (s :: Section).name :: ImmutableBytes
  interface Symbol
  property (s :: Symbol).name :: ImmutableBytes
){
  The @tech(~key: "ELF handle"){handles} that stand for a
  section (of any kind) and for a symbol, respectively, and
  their names.
}
