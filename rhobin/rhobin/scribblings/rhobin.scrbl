#lang rhombus/scribble/manual

@title{Rhobin: Native Binaries in Rhombus}

@margin_note{This is a work-in-progress; expect missing
features, sharp edges, and frequent breaking changes!}

Rhobin is a collection of
@docref(ModulePath'lib("rhombus/scribblings/main/rhombus.scrbl")')
libraries for reading, writing, and otherwise manipulating
native binaries (object files and the like), with each
format represented as plain, immutable Rhombus data.

@table_of_contents()

@include_section("aarch64.scrbl")
@include_section("disasm.scrbl")
@include_section("elf.scrbl")
@include_section("jitlink.scrbl")
@include_section("llvm.scrbl")
@include_section("macho.scrbl")
@include_section("x86.scrbl")
