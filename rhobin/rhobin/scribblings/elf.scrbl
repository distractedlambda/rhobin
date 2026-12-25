#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/visitor open
      rhombus open)

@title(~style: #'toc, ~tag: "elf"){ELF Object Files}

@docmodule(~open, rhobin/elf)

The @rhombusmodname(rhobin/elf) library reads and writes
@hyperlink("https://gabi.xinuos.com/"){ELF} relocatable
object files (the @filepath{.o} files that compilers and
assemblers produce on most Unix-like systems).

The library has no data structure for an object. Instead, an
object is a sequence of calls to the methods of a
@tech(~key: "ELF visitor"){visitor}: one for each section,
symbol, relocation, and so on. Any source of those calls can
be combined with any visitor:
@itemlist(
  @item{The calls come from @rhombus(decode), for the object
  in a file, or from a compiler, for the object that it
  generates.},

  @item{The visitor is an @rhombus(ObjectBuilder, ~class),
  which writes the object as a file, or a program's own
  subclass of @rhombus(ObjectVisitor, ~class), which
  extracts whatever the program needs.})

The library interprets the sections that tie an object
together: string tables, symbol tables, relocations, and
section groups. The contents of all other sections, such as
code and debug information, are uninterpreted bytes.

It supports 32-bit and 64-bit objects of either byte order,
for any machine, but not executables or shared libraries.
@secref("elf-unsupported") lists what else it does not
support.

@local_table_of_contents(~style: #'#{immediate-only})

@include_section("elf/guide.scrbl")
@include_section("elf/reference.scrbl")
