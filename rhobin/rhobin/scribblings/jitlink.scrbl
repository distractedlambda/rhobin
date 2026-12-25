#lang rhombus/scribble/manual

@(import:
    meta_label:
      ffi open
      rhobin/jitlink/elf open
      rhobin/jitlink/linker open
      rhobin/jitlink/macho open)

@title(~style: #'toc, ~tag: "jitlink"){In-Memory Linking}

@docmodule(~open, rhobin/jitlink)

The @rhombusmodname(rhobin/jitlink) library links
relocatable objects into the running process, and makes the
functions and data that they define available as pointers in
the sense of @rhombusmodname(ffi).

It is intended as the last stage of a JIT compiler. Code can
be compiled to an object (with LLVM, for example), and then
loaded and called, without being written to a file or linked
into a shared library.

Linking an object takes two steps:
@itemlist(
  @item{Make a @tech{link graph} of the object, with
  @rhombus(elf_graph) or @rhombus(macho_graph) for an object
  file. A compiler that generates objects itself can instead
  call the methods of an @rhombus(ElfGraphBuilder, ~class)
  or a @rhombus(MachOGraphBuilder, ~class), without making
  an object file.},

  @item{Add the graph to a @rhombus(Linker, ~class), which
  loads it. A linker owns a namespace of symbols, to which
  graphs contribute their definitions, and in which they
  find the definitions that they refer to.})

The library has these limits:
@itemlist(
  @item{It runs only on Linux and macOS, on x86-64 and
  AArch64.},

  @item{It supports neither thread-local storage nor
  unwinding (and thus exceptions) through loaded code.
  @secref("jitlink-unsupported") lists what else it does not
  support.})

@local_table_of_contents(~style: #'#{immediate-only})

@include_section("jitlink/guide.scrbl")
@include_section("jitlink/reference.scrbl")
