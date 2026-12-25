#lang rhombus/scribble/manual

@(import:
    meta_label:
      ffi open
      rhobin/jitlink/linker open
      rhobin/jitlink/macho open
      rhobin/macho/builder open
      rhobin/macho/decode open
      rhobin/macho/handle open
      rhobin/macho/symbol open
      rhobin/macho/visitor open
      rhombus open:
        except: Symbol)

@title(~tag: "jitlink-macho"){Graphs of Mach-O Objects}

@docmodule(~open, rhobin/jitlink/macho)

@doc(
  fun macho_graph(
    source :: Bytes || Port.Input
  ) :: LinkGraph
){
  Makes a @tech{link graph} of a Mach-O relocatable object
  file. The @rhombus(source) is either the file's contents
  or a port to read them from, until an end-of-file. This is
  the same as decoding the file with a
  @rhombus(MachOGraphBuilder, ~class).

  It is an error if the object file is malformed (see
  @rhombus(decode)), or if it uses a feature that is not
  supported.
}

@doc(
  class MachOGraphBuilder():
    extends ObjectVisitor
    nonfinal
){
  A @tech(~key: "Mach-O visitor"){visitor} that makes a
  @tech{link graph} of the object that it visits, which its
  @rhombus(ObjectVisitor.finish) method returns.
  @secref("jitlink-graph-builders") describes how to use it.

  For example, assuming that @rhombus(code) has the
  AArch64 instructions of a function that returns an
  integer, the following loads the function as @tt{answer}:

  @rhombusblock(
    def b = MachOGraphBuilder()
    b.set_header(#'arm64)
    def text:
      b.section(
        b.segment(), "__TEXT", "__text",
        ~attributes: {#'pure_instructions}, ~alignment: 4,
        ~content: code)
    b.symbol("_answer", ~section: text, ~external: #true)

    def linker = Linker()
    linker.add_graph(b.finish())
    def answer = cast (() -> int_t) linker.resolve("answer")
  )

  Load commands other than segments have no effect on the
  graph.

  As in an object file, most addends are in the contents of
  the section that is relocated. A reference to a section
  (with @rhombus(RelocationVisitor.section_relocation)) goes
  to whatever the contents refer to in a layout with
  sections at the addresses that they were visited with.

  Finishing fails with an error if a relocation that must be
  followed by another one is not.
}

@//=============================================================================
@section(~tag: "jitlink-macho-objects"){Supported Mach-O Objects}

Every section is loaded, except for:
@itemlist(
  @item{those that say that they are in the @tt{__DWARF},
  @tt{__LD}, or @tt{__LLVM} segment;},

  @item{those with the @rhombus(#'debug) attribute; and},

  @item{@tt{__eh_frame}.})

All relocation types for x86-64 and arm64 are supported, in
the forms that compilers produce, except for those of
thread-local variables and (on arm64) authenticated
pointers.

Besides what @secref("jitlink-unsupported") lists, the
following are not supported:
@itemlist(
  @item{scattered relocations;},

  @item{alias (@tt{N_INDR}) and prebound (@tt{N_PBUD})
  symbols;},

  @item{sections of symbol stubs or symbol pointers, which
  compilers do not produce in relocatable objects; and},

  @item{sections of interposing pairs
  (@rhombus(#'interposing)), initializers given by offset
  (@rhombus(#'init_func_offsets)), or DTrace probes
  (@rhombus(#'dtrace_dof)).})
