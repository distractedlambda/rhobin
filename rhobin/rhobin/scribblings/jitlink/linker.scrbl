#lang rhombus/scribble/manual

@(import:
    meta_label:
      ffi open
      rhobin/jitlink/elf open
      rhobin/jitlink/linker open
      rhobin/jitlink/macho open
      rhombus open)

@(def ffi_doc = ModulePath'lib("rhombus/ffi/scribblings/rhombus-ffi.scrbl")')

@title(~tag: "jitlink-linker"){Linkers}

@docmodule(~open, rhobin/jitlink/linker)

@doc(
  class LinkGraph():
    constructor ~none
){
  A @deftech{link graph}: the parts of a relocatable object
  that matter for linking it, in a form that is independent
  of the object's format. @secref("jitlink-graphs")
  describes how to make one. Its contents are internal to
  the library.

  A link graph is immutable and independent of any linker,
  so it can be added to any number of linkers. Adding it to
  the same linker again loads another copy of its code and
  data. That fails, however, if the graph has a global
  definition that is not weak, since the first copy already
  defines the symbol.
}

@doc(
  class Linker():
    constructor ()
){
  A @deftech(~key: "jitlink linker"){linker}, which owns:
  @itemlist(
    @item{a namespace of symbols (see
    @secref("jitlink-symbols")),},

    @item{a list of dynamic libraries, which supply what the
    namespace does not define, and},

    @item{the memory that holds the code and data of the
    graphs added to it (see @secref("jitlink-memory")).})

  A new linker has no symbols and no libraries.
}

@//=============================================================================
@section(~tag: "jitlink-symbols"){Symbols}

A name in a linker's namespace refers to the address of a
function or of data. It is defined by a graph (see
@secref("jitlink-adding")) or by @rhombus(Linker.define).
There is no way to remove or replace a definition.

Symbol names are byte strings, and need not be UTF-8. A name
given as a string stands for its UTF-8 encoding, so
@rhombus("main") and @rhombus(#"main") name the same symbol.

Names are those that C code would use. ELF symbol names are
used as they are, while the leading underscore of a Mach-O
symbol name is removed. For example, @tt{_main} in a Mach-O
object is known as @tt{main}.

@doc(
  method (linker :: Linker).define(
    name :: Bytes || ReadableString,
    ptr :: ptr_t
  ) :: Void
){
  Defines the @rhombus(name) as the address of the
  @rhombus(ptr), which can point to either a function (such
  as a callback into Rhombus, created with @rhombus(cast))
  or data.

  It is an error if the name is already defined, whether by
  a graph or by a previous @rhombus(Linker.define). An
  export of a library does not count.

  The linker keeps the @rhombus(ptr) reachable for as long
  as it is reachable itself. This keeps a callback alive for
  as long as loaded code might call it.

  It is undefined behavior for the @rhombus(ptr) to be a
  @tech(~doc: ffi_doc){gcable pointer} to memory that the
  garbage collector might move, since its address is what
  loaded code sees. That is the case for memory allocated
  with @rhombus(new) without @rhombus(~immobile) or
  @rhombus(~manual), but not for callbacks, which are
  immobile.
}

@doc(
  method (linker :: Linker).add_library(lib :: Lib) :: Void
){
  Adds a dynamic library to the end of the linker's list.
  The libraries are searched in order, for references that
  no definition satisfies and by @rhombus(Linker.resolve).

  For example, @rhombus(Lib.load(#false)) makes the symbols
  that are already loaded in the process available,
  including those of the C library.

  A library's exports are found by name as needed, rather
  than added to the namespace. They therefore never conflict
  with definitions, and a definition always takes precedence
  over an export with the same name.
}

@doc(
  method (linker :: Linker).resolve(
    name :: Bytes || ReadableString,
    ~fail: fail :: maybe(() -> maybe(ptr_t)) = #false
  ) :: maybe(ptr_t)
){
  Returns a pointer to the function or data that the
  @rhombus(name) refers to: a definition in the namespace if
  there is one, and otherwise an export of one of the
  linker's libraries. For a name defined with
  @rhombus(Linker.define), the result is the pointer that it
  was defined with.

  If the @rhombus(name) is not found, the result is that of
  calling @rhombus(fail). If @rhombus(fail) is
  @rhombus(#false), an error is thrown instead, as for
  @rhombus(Lib.find).
}

@//=============================================================================
@section(~tag: "jitlink-adding"){Adding Graphs}

@doc(
  method (linker :: Linker).add_graphs(
    graphs :: List.of(LinkGraph)
  ) :: Void
){
  Loads the @rhombus(graphs) into memory, resolves their
  references, relocates them accordingly, and adds their
  global symbols to the namespace.

  The graphs added by one call form a
  @deftech(~key: "jitlink batch"){batch}, which is linked as
  if its graphs were of a single object. They are loaded
  together into one region of memory, and can refer to each
  other.

  Linking is eager: every reference must resolve when its
  graph is added. A graph can thus refer to definitions that
  were added before it or that are in the same batch, but
  not to later ones, so mutually dependent objects must be
  added together.

  Each graph must be of an object for the host's
  architecture. Its format does not matter: either format's
  graphs can be added on either Linux or macOS, and a batch
  can mix them. Whether the code then works depends on
  whether it is compatible with the host's ABI and
  libraries.
}

@doc(
  method (linker :: Linker).add_graph(graph :: LinkGraph)
    :: Void
){
  Adds one graph, as a @tech(~key: "jitlink batch"){batch}
  of its own. This is the same as calling
  @rhombus(Linker.add_graphs) with a list of just the
  @rhombus(graph).
}

@subsection(~tag: "jitlink-definitions"){Definitions}

Every global symbol of a graph is added to the namespace,
regardless of its visibility. From the perspective of an
object, all of the code in a linker forms a single
@italic{linkage unit}, within which hidden symbols are just
as visible as any others. Local symbols are not added.

If a @tech(~key: "jitlink batch"){batch} has several
definitions of a name, one of them takes precedence:
@itemlist(
  ~style: #'ordered,
  @item{the definition that is neither weak nor common, of
  which there can be only one;},

  @item{otherwise the common symbols, which are merged into
  one with the largest of their sizes and the largest of
  their alignments; or},

  @item{otherwise the first weak definition, in the order of
  the graphs.})

A weak definition or common symbol that takes precedence in
its batch still gives way to an existing definition in the
namespace, so that all references to the name, including
those within the batch, resolve to the existing one. It does
@italic{not} give way to a library's export. A common symbol
that does not give way is allocated as zero-filled data.

In contrast, a definition that is neither weak nor common
conflicts with any existing definition, even a weak one,
which is an error.

@subsection(~tag: "jitlink-references"){References}

A reference to a global symbol resolves to the first of
these that exists:
@itemlist(
  ~style: #'ordered,
  @item{a definition in the same batch, unless it gives way
  as described above;},

  @item{a definition in the namespace; or},

  @item{an export of one of the linker's libraries, in the
  order that they were added.})

A weak reference that does not resolve refers to the null
address. An undefined symbol need not resolve if nothing
that is loaded refers to it, such as when only unwind or
debug information does.

The linker places each batch wherever the operating system
maps its memory, so what a reference can reach depends on
how the code refers to it:
@itemlist(
  @item{A call or jump to a function outside the batch goes
  directly to the function if the branch can reach it (that
  is, within 2 GiB on x86-64, or 128 MiB on AArch64).
  Otherwise, it goes through a stub, which can reach any
  address. On AArch64, this applies to @tt{b} and @tt{bl},
  but not to conditional branches, which have no stubs.},

  @item{Data outside the batch can be reached reliably only
  through an entry of the global offset table or an absolute
  address. Code that refers to data in other batches or in
  libraries should therefore be compiled as
  position-independent (e.g., with @tt{-fPIC}), or for the
  large code model.})

@subsection(~tag: "jitlink-errors"){Errors}

Adding graphs fails with an error in these cases:
@itemlist(
  @item{A graph is for a different architecture.},

  @item{A section is aligned more strictly than the page
  size.},

  @item{A global symbol is defined in a section that is not
  loaded.},

  @item{A relocation is outside of its section, or refers to
  a symbol in a section that is not loaded.},

  @item{A reference that is not weak does not resolve.},

  @item{A batch has more than one definition of a name that
  is neither weak nor common, or such a definition conflicts
  with an existing one.},

  @item{A relocated value does not fit where it is to be
  stored.})

The linker is then unchanged: none of the batch's graphs are
added, and its memory is unmapped immediately. Where the
error needs to identify a graph of several, it does so by
the graph's position in the list, counting from 0.

@//=============================================================================
@section(~tag: "jitlink-memory"){Memory}

Each batch is loaded into fresh pages, whose protection
depends on what they hold:
@itemlist(
  @item{code is readable and executable;},

  @item{read-only data, including the entries of the global
  offset table, is readable; and},

  @item{other data is readable and writable.})

The linker never writes to a page after its batch is loaded.
Only loaded code, or code given pointers to its data, does.

Memory is never freed piecemeal. All of a linker's memory is
unmapped together, once the linker itself becomes
unreachable.

It is undefined behavior to use anything that a linker has
loaded once the linker is unreachable, whether by:
@itemlist(
  @item{calling a function derived from a pointer that
  @rhombus(Linker.resolve) returned,},

  @item{dereferencing such a pointer, or},

  @item{returning into loaded code, or otherwise running
  it.})

A program must therefore keep a linker reachable for as long
as it might use anything loaded by it.

@//=============================================================================
@section(~tag: "jitlink-threads"){Threads}

All methods of a linker can be called concurrently from
multiple Rhombus threads, whether coroutine threads or
parallel threads:
@itemlist(
  @item{Each change to the namespace is atomic, so that
  @rhombus(Linker.resolve) sees either all or none of a
  batch's definitions.},

  @item{A thread that resolves a symbol sees the loaded code
  and data that the symbol leads to, without any
  synchronization of its own with the thread that loaded
  them.},

  @item{Changes exclude each other with a lock, which is
  held throughout each change. Batches are therefore linked
  one at a time, even by parallel threads.},

  @item{@rhombus(Linker.resolve) never takes the lock.})
