#lang rhombus/scribble/manual

@title{Rhobin: Native Binaries in Rhombus}

@margin_note{This is a work-in-progress; expect missing
features, sharp edges, and frequent breaking changes!}

Rhobin is a collection of
@docref(ModulePath'lib("rhombus/scribblings/main/rhombus.scrbl")')
libraries for reading, writing, and otherwise manipulating
native binaries (object files and the like).

The libraries share a design. None has a data structure for
a whole object file, module, or listing; instead, whatever
reads one calls the methods of a @italic{visitor} for each
of its parts, and whatever writes or prints one is a
visitor. A program can thus read just what it needs by
defining a visitor of its own, and a compiler can generate
an object without an intermediate representation of it, by
calling the methods of a visitor that writes one.

@table_of_contents()

@include_section("aarch64.scrbl")
@include_section("disasm.scrbl")
@include_section("elf.scrbl")
@include_section("jitlink.scrbl")
@include_section("llvm.scrbl")
@include_section("macho.scrbl")
@include_section("x86.scrbl")
