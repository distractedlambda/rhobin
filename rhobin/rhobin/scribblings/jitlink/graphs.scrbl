#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/jitlink/elf open
      rhobin/jitlink/linker open
      rhobin/jitlink/macho open
      rhombus open)

@title(~tag: "jitlink-graphs"){Making Link Graphs}

A @tech{link graph} is made from a relocatable object in one
of two ways:
@itemlist(
  @item{@rhombus(elf_graph) and @rhombus(macho_graph) make
  one of an object file.},

  @item{An @rhombus(ElfGraphBuilder, ~class) or
  @rhombus(MachOGraphBuilder, ~class) makes one of the
  object that its methods visit.})

The functions decode the object file with the graph builder
for its format. This section describes what both formats
have in common.

Making a graph involves no linker, so parallel threads can
make graphs at the same time.

@//=============================================================================
@section(~tag: "jitlink-graph-builders"){Graph Builders}

A graph builder is a visitor of objects, for the visitors
that @secref("elf-visitor") and @secref("macho-object")
describe. Its @rhombus(finish, ~datum) method returns the
@rhombus(LinkGraph, ~class), after which the builder cannot
be used any more.

A compiler can call the methods of a graph builder just as
it would call those of the format's
@rhombus(ObjectBuilder, ~datum), to link an object without
writing and then decoding an object file:
@itemlist(
  @item{The methods for sections, symbols, and the like
  return handles, which belong to the one object.},

  @item{The header must come first. Anything else can be
  visited in any order in which something is visited before
  what refers to it.},

  @item{The @rhombus(relocations, ~datum) method always
  returns a visitor, never @rhombus(#false). The relocations
  of a section that is not loaded are ignored.})

A method fails with an error, and adds nothing, in these
cases:
@itemlist(
  @item{It visits something that is not supported.},

  @item{An argument that must be a part of the same object,
  such as a section or symbol, is not.},

  @item{An argument could not come from an object file, such
  as a symbol name that contains a NUL character.})

A graph builder can be subclassed to change how an object
file is linked. For example, overriding
@rhombus(symbol, ~datum) can rename symbols. To use such a
subclass, pass an instance to the format's
@rhombus(decode, ~datum) function.

@//=============================================================================
@section(~tag: "jitlink-unsupported"){Unsupported Features}

The following are not supported, for either format:
@itemlist(
  @item{architectures other than x86-64 and AArch64, and
  objects that are not 64-bit and little-endian;},

  @item{operating systems other than Linux and macOS;},

  @item{thread-local storage; and},

  @item{sections aligned more strictly than the page size.})

Static initializers and finalizers (such as C++ constructors
of global objects) are not run, since a JIT compiler has
little use for them. Sections that list them are loaded like
any other data.

Unwind information is neither loaded nor registered with the
system's unwinder. Exceptions therefore cannot propagate
through loaded code, and debuggers and profilers cannot
unwind its frames reliably.

@secref("jitlink-elf-objects") and
@secref("jitlink-macho-objects") list what is supported and
unsupported for just one format.
