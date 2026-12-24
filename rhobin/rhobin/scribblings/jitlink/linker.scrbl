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

Adding a @tech{link graph} to a linker loads it into memory
that the linker maps for it, resolves each of its references
(to a definition in the same graph, to one already in the
linker's namespace, or else to an export of one of the
linker's dynamic libraries), relocates it accordingly, and
finally adds its global symbols to the namespace. Linking is
eager; that is, every reference must resolve as its graph is
added, so a graph can refer only to definitions that precede
it, or to those of the graphs added along with it (as a
@tech(~key: "jitlink batch"){batch}); mutually-dependent
objects must therefore be added together.

@doc(
  class LinkGraph():
    constructor ~none
){
  A @deftech{link graph}, which is made of an object by
  @rhombus(elf_graph) or @rhombus(macho_graph), or by the
  visitors that those functions use. Its contents are
  internal to the library.

  A link graph is immutable, and it is independent of any
  linker, so it can be added to any number of linkers. It
  can even be added to the same linker again, which loads
  another copy of its code and data; that fails, however, if
  the graph has a global definition that is not weak, since
  the first copy already defines the symbol.
}

@doc(
  class Linker():
    constructor ()
){
  A @deftech(~key: "jitlink linker"){linker}, which owns a
  namespace of symbols and the memory that holds the code
  and data of the graphs added to it.

  Each graph's code and data are loaded into fresh pages,
  which are mapped readable and executable for code,
  readable for read-only data (including the entries of the
  graph's global offset table), and readable and writable
  for other data; nothing is ever written to a page after
  its graph is loaded, except by the loaded code itself (or
  code given pointers to its data). Memory is never freed
  piecemeal: there is no way to remove a symbol or a graph,
  and all of a linker's memory is unmapped together once the
  linker itself becomes unreachable.

  It is undefined behavior to use anything that a linker has
  loaded once the linker is unreachable, whether by calling
  a function derived from a pointer that
  @rhombus(Linker.resolve) returned, by dereferencing such a
  pointer, or by returning into (or otherwise running)
  loaded code; a program must therefore keep a linker
  reachable for as long as it might use anything loaded by
  it.

  All methods of a linker can be called concurrently from
  multiple Rhombus threads, whether coroutine threads or
  parallel threads. Each change to the namespace is atomic,
  so that resolution sees either all or none of a
  @tech(~key: "jitlink batch"){batch}'s definitions, and a
  batch that fails to load contributes none of them (and its
  memory is unmapped immediately); moreover, a thread that
  resolves a symbol sees the loaded code and data that the
  symbol leads to, without any synchronization of its own
  with the thread that loaded them. Changes exclude each
  other using a lock, which is held throughout each change
  (including the whole of linking a batch, so that batches
  are linked one at a time, even by parallel threads) but
  which a resolution never takes. Making a graph involves no
  linker, so parallel threads can make graphs at the same
  time.
}

@doc(
  method (linker :: Linker).add_graph(graph :: LinkGraph)
    :: Void
  method (linker :: Linker).add_graphs(
    graphs :: List.of(LinkGraph)
  ) :: Void
){
  Loads @rhombus(graph) (the first form) or every graph of
  @rhombus(graphs) (the second form), resolves their
  references, relocates them, and adds their global symbols
  to the namespace of @rhombus(linker). The graphs added by
  one call form a @deftech(~key: "jitlink batch"){batch},
  which is linked as if its graphs were of a single object;
  in particular, they can refer to each other, and are
  loaded together into one region of memory, so that
  references between them work just as references within an
  object do.

  Each graph must be of an object for the host's
  architecture. Graphs of either format's objects are
  accepted on either Linux or macOS (and a batch can mix
  them), since nothing about loading a graph depends on the
  operating system; whether its code then works, however,
  depends on whether it is compatible with the host's ABI
  and libraries.

  Symbol names are those that C code would use: the leading
  underscore of a Mach-O symbol name is removed (so that,
  for example, @tt{_main} is known as @tt{main}), while ELF
  symbol names are used as they are. Every global symbol is
  added to the namespace, regardless of its visibility; from
  the perspective of an object, all of the code in a linker
  forms a single @italic{linkage unit}, within which hidden
  symbols are just as visible as any others. Local symbols
  are not added. Symbol names are byte strings, and need not
  be UTF-8; a name given as a string (to
  @rhombus(Linker.define) or @rhombus(Linker.resolve))
  stands for its UTF-8 encoding, so @rhombus("main") and
  @rhombus(#"main") name the same symbol.

  A reference resolves to a definition in the same batch if
  there is one, then to a definition in the namespace, and
  finally to an export of one of the linker's libraries (in
  the order that they were added). Of a batch's definitions
  of a name, a non-weak definition takes precedence over
  common symbols, which take precedence over weak
  definitions; there can be only one non-weak definition,
  while common symbols are merged into one (of the largest
  of their sizes and alignments), and the first of several
  weak definitions (in the order of @rhombus(graphs)) takes
  precedence over the rest. Unless it is non-weak, the
  definition that takes precedence gives way in turn to an
  existing definition in the namespace (but @italic{not} to
  a library's export), so that all references to it,
  including those within the batch, resolve to the existing
  definition instead; a common symbol is otherwise allocated
  as zero-filled data. A weak reference that does not
  resolve refers to the null address. An undefined symbol
  that nothing loaded refers to (because only unwind or
  debug information does, for example) need not resolve.

  A call or jump to a function that is not in the same batch
  goes directly to it when the function is within range of
  the branch (that is, within 2 GiB on x86-64, or 128 MiB on
  AArch64), and otherwise through a stub, which can reach
  any address. Data that is not in the same batch, however,
  can be reached only through an entry of the global offset
  table or an absolute address, since the linker places each
  batch wherever the operating system maps its memory; code
  that refers to data in other batches (or libraries) should
  therefore be compiled as position-independent (e.g., with
  @tt{-fPIC}), or for the large code model.

  Adding graphs fails with an error, leaving the linker
  unchanged, when a graph is for a different architecture,
  when a relocation is outside of its section or refers to a
  symbol in a section that is not loaded, when a reference
  does not resolve (and is not weak), when a batch has more
  than one non-weak definition of a name, when a non-weak
  definition conflicts with an existing definition, or when
  a relocated value does not fit where it is to be stored.
  When a batch fails, none of its graphs are added, and the
  error identifies a graph (where it needs to) by its
  position in @rhombus(graphs), counting from 0.
}

@doc(
  method (linker :: Linker).add_library(lib :: Lib) :: Void
){
  Adds @rhombus(lib) to the dynamic libraries of
  @rhombus(linker), which are searched (in the order that
  they were added) for references that no definition
  satisfies, and by @rhombus(Linker.resolve). For example,
  @rhombus(Lib.load(#false)) makes the symbols already
  loaded in the process (including those of the C library)
  available.

  A library's exports are found by name as needed, rather
  than added to the namespace; they therefore never conflict
  with definitions, and a definition always takes
  precedence over an export with the same name.
}

@doc(
  method (linker :: Linker).define(
    name :: Bytes || ReadableString,
    ptr :: ptr_t
  ) :: Void
){
  Adds @rhombus(name) to the namespace of @rhombus(linker),
  defined as the address of @rhombus(ptr), which can point
  to either a function (such as a callback into Rhombus,
  created with @rhombus(cast)) or data. The linker keeps
  @rhombus(ptr) reachable for as long as it is reachable
  itself, which in particular keeps a callback alive for as
  long as loaded code might call it.

  Defining a name fails with an error if the name is already
  defined, whether by a graph or by a previous
  @rhombus(Linker.define); a definition from a library does
  not count, however.

  It is undefined behavior for @rhombus(ptr) to be a
  @tech(~doc: ffi_doc){gcable pointer} to memory that the
  garbage collector might move (as it might for memory
  allocated with @rhombus(new) without @rhombus(~immobile)
  or @rhombus(~manual)), since the address is what loaded
  code sees; callbacks are immobile.
}

@doc(
  method (linker :: Linker).resolve(
    name :: Bytes || ReadableString,
    ~fail: fail :: maybe(() -> maybe(ptr_t)) = #false
  ) :: maybe(ptr_t)
){
  Returns a pointer to what @rhombus(name) refers to in
  @rhombus(linker), whether a function or data: a definition
  in the namespace if there is one, and otherwise an export
  of one of the linker's libraries. For a name defined with
  @rhombus(Linker.define), the result is the pointer that it
  was defined with.

  If @rhombus(name) is not found, the result is that of
  calling @rhombus(fail), or (if @rhombus(fail) is
  @rhombus(#false)) an error is thrown, as for
  @rhombus(Lib.find).
}
