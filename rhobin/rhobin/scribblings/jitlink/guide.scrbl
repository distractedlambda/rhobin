#lang rhombus/scribble/manual

@(import:
    meta_label:
      ffi open
      rhobin/elf/builder open
      rhobin/elf/visitor open
      rhobin/jitlink/elf open
      rhobin/jitlink/linker open
      rhobin/jitlink/macho open
      rhombus open)

@(def jitlink_eval = make_rhombus_eval())

@examples(
  ~eval: jitlink_eval
  ~hidden:
    import:
      ffi open
      rhobin/elf/builder open
      rhobin/jitlink open
)

@title(~tag: "jitlink-guide"){In-Memory Linking Guide}

This guide introduces the library by example.
@secref("jitlink-reference") has the details.

The examples import @rhombusmodname(ffi) and
@rhombusmodname(rhobin/jitlink) with @rhombus(open), and use
ELF objects, which work on both Linux and macOS.

@//=============================================================================
@section(~tag: "jitlink-guide-loading"){Loading and Calling Code}

The input is normally an object file from a compiler, as a
byte string. To keep this example self-contained, it is one
made with an ELF @rhombus(ObjectBuilder, ~class) instead. It
defines a function @tt{inc}, which adds 1 to its argument,
with the machine code for whichever processor runs the
example:

@examples(
  ~eval: jitlink_eval
  ~defn:
    def inc_code:
      match system.arch()
      | #'aarch64: #"\x00\x04\x00\x11\xC0\x03\x5F\xD6"
      | #'x86_64: #"\x8D\x47\x01\xC3"
  ~defn:
    def inc_object:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(system.arch())
      def text:
        b.section(
          ".text", ~flags: {#'alloc, #'execinstr},
          ~alignment: 4, ~content: inc_code)
      def symtab = b.symbol_table(".symtab", ~alignment: 8)
      b.symbol(
        symtab, "inc", ~section: text, ~binding: #'global)
      b.finish()
      out.get_bytes()
)

To load the object, make a @tech{link graph} of it, and add
that to a @rhombus(Linker, ~class). Then
@rhombus(Linker.resolve) returns a pointer to the function,
which @rhombus(cast) converts to a function that Rhombus can
call:

@examples(
  ~eval: jitlink_eval
  ~repl:
    def linker = Linker()
    linker.add_graph(elf_graph(inc_object))
    def inc = cast ((int_t) -> int_t) linker.resolve("inc")
    inc(41)
)

The code stays loaded for as long as the linker is
reachable. The function @rhombus(inc, ~datum) does not keep
the linker reachable, so a program must do so itself for as
long as it might call the function (see
@secref("jitlink-memory")).

For a Mach-O object, use @rhombus(macho_graph) instead of
@rhombus(elf_graph). A C function has the same name either
way, without Mach-O's leading underscore.

@//=============================================================================
@section(~tag: "jitlink-guide-builders"){Skipping the Object File}

A compiler that generates objects itself need not write an
object file only to have it decoded. An
@rhombus(ElfGraphBuilder, ~class) has the same methods as an
@rhombus(ObjectBuilder, ~class), but its
@rhombus(finish, ~datum) method returns a graph.

The following makes the graph of an object with a function
@rhombus(name, ~datum) that jumps to another function,
@rhombus(target, ~datum), which the object does not define.
The instruction is @tt{b} on AArch64, with an
@tt{R_AARCH64_JUMP26} relocation (whose number is 282), and
@tt{jmp} on x86-64, with an @tt{R_X86_64_PLT32} relocation
(4).

@examples(
  ~eval: jitlink_eval
  ~defn:
    fun jump_graph(name, target):
      def (code, offset, type, addend):
        match system.arch()
        | #'aarch64: values(#"\x00\x00\x00\x14", 0, 282, 0)
        | #'x86_64: values(#"\xE9\x00\x00\x00\x00", 1, 4, -4)
      def b = ElfGraphBuilder()
      b.set_header(system.arch())
      def text:
        b.section(
          ".text", ~flags: {#'alloc, #'execinstr},
          ~alignment: 4, ~content: code)
      def symtab = b.symbol_table(".symtab")
      b.symbol(
        symtab, name, ~section: text, ~binding: #'global)
      def callee = b.symbol(symtab, target, ~binding: #'global)
      def rela = b.relocation_section(".rela.text")
      def rb = b.relocations(rela, symtab, text)
      rb.relocation(offset, type, callee, addend)
      rb.finish()
      b.finish()
)

A @rhombus(MachOGraphBuilder, ~class) does the same for a
compiler that generates Mach-O objects.

@//=============================================================================
@section(~tag: "jitlink-guide-symbols"){Providing What Code Refers To}

Whatever a graph refers to must be available when the graph
is added. Besides the definitions of graphs that were added
earlier, there are two sources of it.

@rhombus(Linker.define) gives a name to a pointer, such as
one to a callback into Rhombus:

@examples(
  ~eval: jitlink_eval
  ~defn:
    fun log_int(n):
      println("called with " +& n)
      n
  ~repl:
    linker.define(
      "log_int",
      cast ~from ((int_t) -> int_t) ~to (ptr_t) log_int)
    linker.add_graph(jump_graph("call_log", "log_int"))
    def call_log:
      cast ((int_t) -> int_t) linker.resolve("call_log")
    call_log(5)
)

@rhombus(Linker.add_library) makes all the exports of a
dynamic library available. The library
@rhombus(Lib.load(#false)) stands for everything that is
already loaded in the process, including the C library:

@examples(
  ~eval: jitlink_eval
  ~repl:
    linker.add_library(Lib.load(#false))
    linker.add_graph(jump_graph("call_abs", "abs"))
    def call_abs:
      cast ((int_t) -> int_t) linker.resolve("call_abs")
    call_abs(-7)
)

@//=============================================================================
@section(~tag: "jitlink-guide-batches"){Linking Several Objects Together}

Objects that refer to each other must be added at the same
time, with @rhombus(Linker.add_graphs). Here, the first
graph refers to the second, which refers to the @tt{inc}
that was loaded above:

@examples(
  ~eval: jitlink_eval
  ~repl:
    linker.add_graphs(
      [jump_graph("first", "second"),
       jump_graph("second", "inc")])
    def first = cast ((int_t) -> int_t) linker.resolve("first")
    first(1)
)
