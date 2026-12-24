#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/decode open
      rhobin/macho/visitor open
      rhombus open)

@(def macho_eval = make_rhombus_eval())

@examples(
  ~eval: macho_eval
  ~hidden:
    import:
      rhobin/macho/builder open
      rhobin/macho/command open
      rhobin/macho/decode open
      rhobin/macho/visitor open
)

@title(~style: #'toc, ~tag: "macho"){Mach-O Object Files}

@docmodule(~open, rhobin/macho)

The @rhombusmodname(rhobin/macho) library reads and writes
Mach-O relocatable object files (that is, the @filepath{.o}
files produced by compilers and assemblers for Apple
platforms).

The library has no data structure for an object. Instead, an
object is a sequence of calls to the methods of a
@tech(~key: "Mach-O visitor"){visitor}, one for each load
command, section, symbol, and relocation that the object
consists of:
@itemlist(
  @item{the function @rhombus(decode) makes the calls for
  the object in a file, and a compiler makes those for the
  object that it generates; whereas},

  @item{an @rhombus(ObjectBuilder, ~class) writes the object
  that it is called for as a file, and a program's own
  subclass of @rhombus(ObjectVisitor, ~class) extracts
  whatever the program needs.})

For example, this builds an object that defines a function,
and then lists the object's symbols:

@examples(
  ~eval: macho_eval
  ~defn:
    def answer_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'arm64, ~flags: {#'subsections_via_symbols})
      def text:
        b.section(
          b.segment(), "__TEXT", "__text",
          ~attributes: {#'pure_instructions, #'some_instructions},
          ~alignment: 4,
          // mov w0, #42; ret
          ~content: #"\x40\x05\x80\x52\xC0\x03\x5F\xD6")
      b.build_version(#'macos, Version(13))
      b.symbol("_answer", ~section: text, ~external: #true)
      b.finish()
      out.get_bytes()
  ~defn:
    class SymbolPrinter():
      extends ObjectVisitor
      override method symbol(name, ~value: value = 0, ~& options):
        println(name, " ", value)
        name
  ~repl:
    answer_bytes.length()
    decode(answer_bytes, SymbolPrinter())
)

The library interprets the commands that tie an object
together (segments and their sections, the symbol tables,
and relocations), along with those that record build
information and linker options; it keeps the contents of all
other commands, and of all sections, as raw bytes.

The @rhombusmodname(rhobin/macho) module reexports
everything from the modules that the following sections
document, each of which can also be imported on its own. The
modules are in several packages, so that a program can
depend on only the parts that it uses:
@itemlist(
  @item{@tt{rhobin-macho-decode-lib} has
  @rhombusmodname(rhobin/macho/decode);},

  @item{@tt{rhobin-macho-builder-lib} has
  @rhombusmodname(rhobin/macho/builder);},

  @item{@tt{rhobin-macho-common-lib}, on which those two
  depend, has the others; and},

  @item{@tt{rhobin-macho-lib} has
  @rhombusmodname(rhobin/macho) itself, and depends on all
  of them.})

Other libraries have modules that export some of the same
names (such as @rhombusmodname(rhobin/elf)), so a program
that uses several of them can import the modules without
@rhombus(open, ~impo), and refer to
@rhombus(macho.ObjectVisitor, ~datum), for example.

@local_table_of_contents()

@include_section("macho/visitors.scrbl")
@include_section("macho/decode.scrbl")
@include_section("macho/builder.scrbl")
@include_section("macho/visitor.scrbl")
@include_section("macho/handle.scrbl")
@include_section("macho/header.scrbl")
@include_section("macho/command.scrbl")
@include_section("macho/section.scrbl")
@include_section("macho/symbol.scrbl")

@//=============================================================================
@section(~tag: "macho-unsupported"){Unsupported Features}

The following are not currently supported:
@itemlist(
  @item{Files other than relocatable objects (such as
  executables, dynamic libraries, and universal binaries).},

  @item{The dynamic symbol table's table of contents, module
  table, external reference table, and external and local
  relocation tables, all of which are empty in relocatable
  objects; decoding an object in which any of them is
  nonempty fails with an error.},

  @item{A segment's address, size, and file range, which the
  builder computes, and the @tt{reserved1} field of sections
  whose type does not use the indirect symbol table, as well
  as the @tt{reserved2} field of zero-fill sections and the
  @tt{reserved3} field of 64-bit sections; decoding drops
  these.},

  @item{Load commands, other than those interpreted by this
  library, that refer to other parts of the file (such as
  @tt{LC_NOTE}); since their contents are kept as raw bytes,
  their offsets are not adjusted when the file's layout
  changes.})
