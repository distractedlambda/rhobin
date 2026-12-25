#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/decode open
      rhobin/macho/visitor open
      rhombus open)

@title(~style: #'toc, ~tag: "macho"){Mach-O Object Files}

@docmodule(~open, rhobin/macho)

The @rhombusmodname(rhobin/macho) library reads and writes
Mach-O relocatable object files (the @filepath{.o} files
that compilers and assemblers produce for Apple platforms).

The library has no data structure for an object. Instead, an
object is a sequence of calls to the methods of a
@tech(~key: "Mach-O visitor"){visitor}: one for each load
command, section, symbol, relocation, and so on. Any source
of those calls can be combined with any visitor:
@itemlist(
  @item{The calls come from @rhombus(decode), for the object
  in a file, or from a compiler, for the object that it
  generates.},

  @item{The visitor is an @rhombus(ObjectBuilder, ~class),
  which writes the object as a file, or a program's own
  subclass of @rhombus(ObjectVisitor, ~class), which
  extracts whatever the program needs.})

The library interprets the load commands that tie an object
together (segments and their sections, and the symbol
tables), relocations, and the commands that record build
information and linker options. It keeps the contents of all
other commands, and of all sections, as raw bytes.

It supports 32-bit and 64-bit objects of either byte order,
but only relocatable ones: not executables, dynamic
libraries, or universal binaries.
@secref("macho-unsupported") lists its other limits.

@local_table_of_contents(~style: #'#{immediate-only})

@include_section("macho/guide.scrbl")
@include_section("macho/reference.scrbl")
