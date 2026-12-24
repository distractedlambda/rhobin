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
  file, which is either @rhombus(source) itself or read from
  it (until an end-of-file). This is the same as decoding
  the file with a @rhombus(MachOGraphBuilder, ~class).

  Making a graph fails with an error if the object file is
  malformed (see @rhombus(decode)), or if it uses a feature
  that is not supported.
}

@doc(
  class MachOGraphBuilder():
    extends ObjectVisitor
    nonfinal
){
  A @tech(~key: "Mach-O visitor"){visitor} that makes a
  @tech{link graph} of the object that it visits, which its
  @rhombus(ObjectVisitor.finish) method returns.

  A compiler can call its methods just as it would call
  those of an @rhombus(ObjectBuilder, ~class), to link an
  object without writing and then decoding an object file.
  For example, assuming that @rhombus(code) has the
  instructions of a function that returns an integer:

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

  The methods that visit segments, sections, and symbols
  return @tech(~key: "Mach-O handle"){handles}, which belong
  to the one object. As with an
  @rhombus(ObjectBuilder, ~class), the header comes first,
  and anything else can be visited in any order in which
  something is visited before what refers to it. Load
  commands other than segments have no effect on the graph.
  The relocations of a section that is not loaded are
  ignored; @rhombus(ObjectVisitor.relocations) nevertheless
  always returns a @rhombus(RelocationVisitor, ~class)
  (rather than @rhombus(#false)).

  As in an object file, most addends are in the contents of
  the section that is relocated, and a reference to a
  section (with
  @rhombus(RelocationVisitor.section_relocation)) goes to
  whatever the contents refer to in a layout with sections
  at the addresses that they were visited with.

  A method fails with an error, and adds nothing, if it
  visits something that is not supported, if an argument is
  not a segment, section, or symbol of the same object, or
  if an argument could not come from an object file, such as
  a symbol name that contains a NUL character. Finishing
  fails with an error if a relocation that must be followed
  by another one is not.
}

@//=============================================================================
@section(~tag: "jitlink-macho-objects"){Supported Mach-O Objects}

Every section is loaded, except for those that say that they
are in the @tt{__DWARF}, @tt{__LD}, or @tt{__LLVM} segment,
those with the @rhombus(#'debug) attribute, and
@tt{__eh_frame}.

All relocation types for x86-64 and arm64 are supported, in
the forms that compilers produce, except for those of
thread-local variables and (on arm64) authenticated
pointers.

Besides what @secref("jitlink-unsupported") lists, scattered
relocations, alias (@tt{N_INDR}) symbols, and sections of
symbol stubs or symbol pointers (which compilers do not
produce in relocatable objects) are not supported.
