#lang rhombus/scribble/manual

@(import:
    meta_label:
      ffi open
      rhobin/jitlink/elf open
      rhobin/jitlink/linker open
      rhobin/jitlink/macho open
      rhombus open)

@title(~style: #'toc, ~tag: "jitlink"){In-Memory Linking}

@docmodule(~open, rhobin/jitlink)

The @rhombusmodname(rhobin/jitlink) library links
relocatable objects into the running process, making the
functions and data that they define available as pointers in
the sense of @rhombusmodname(ffi). It is intended as the
last stage of a JIT compiler: code can be compiled to an
object file (with LLVM, for example), and then loaded and
called without ever being written to a file or linked into a
shared library.

Linking an object takes two steps:
@itemlist(
  @item{A function for the object's format, which is
  @rhombus(elf_graph) or @rhombus(macho_graph), makes a
  @tech{link graph} of an object file, which has only the
  parts of the object that matter for linking it, in a form
  independent of the format. A compiler that generates
  objects itself can instead call the methods of an
  @rhombus(ElfGraphBuilder, ~class) or a
  @rhombus(MachOGraphBuilder, ~class) to make a graph
  without an object file.},

  @item{A @rhombus(Linker, ~class) loads the graph. It owns
  a namespace of symbols, to which graphs contribute their
  definitions, and from which they take the definitions that
  they refer to.})

@rhombusblock(
  import:
    ffi open
    rhobin/jitlink open

  def linker = Linker()
  linker.add_library(Lib.load(#false)) // for the C library
  linker.define(
    "log_value",
    cast ~from ((int_t) -> void_t) ~to (ptr_t) (fun (n): println(n)))
  linker.add_graph(elf_graph(compile(source))) // a byte string
  def entry = cast (() -> int_t) linker.resolve("entry")
  entry()
)

The @rhombusmodname(rhobin/jitlink) module reexports
everything from the modules that the following sections
document, each of which can also be imported on its own. The
modules are in several packages, so that a program can
depend on only the parts that it uses:
@itemlist(
  @item{@tt{rhobin-jitlink-core-lib} has
  @rhombusmodname(rhobin/jitlink/linker), and depends on
  neither format;},

  @item{@tt{rhobin-jitlink-elf-lib} has
  @rhombusmodname(rhobin/jitlink/elf);},

  @item{@tt{rhobin-jitlink-macho-lib} has
  @rhombusmodname(rhobin/jitlink/macho); and},

  @item{@tt{rhobin-jitlink-lib} has
  @rhombusmodname(rhobin/jitlink) itself, and depends on all
  of them.})

@local_table_of_contents()

@include_section("jitlink/linker.scrbl")
@include_section("jitlink/elf.scrbl")
@include_section("jitlink/macho.scrbl")

@//=============================================================================
@section(~tag: "jitlink-unsupported"){Unsupported Features}

The following are not supported, for either format:
@itemlist(
  @item{architectures other than x86-64 and AArch64, and
  objects that are not 64-bit and little-endian;},

  @item{operating systems other than Linux and macOS;},

  @item{thread-local storage;},

  @item{sections aligned more strictly than the page size;
  and},

  @item{static initializers and finalizers (such as C++
  constructors of global objects), since a JIT compiler has
  little use for them. Sections that list them are loaded
  like any other data, but the functions are not run.})

Moreover, unwind information is neither loaded nor
registered with the system's unwinder, so exceptions cannot
propagate through loaded code, and debuggers and profilers
cannot unwind its frames reliably.
