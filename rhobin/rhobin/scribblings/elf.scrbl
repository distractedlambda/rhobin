#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/header open
      rhobin/elf/visitor open
      rhombus open)

@(def elf_eval = make_rhombus_eval())

@examples(
  ~eval: elf_eval
  ~hidden:
    import:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/visitor open
)

@title(~style: #'toc, ~tag: "elf"){ELF Object Files}

@docmodule(~open, rhobin/elf)

The @rhombusmodname(rhobin/elf) library reads and writes
@hyperlink("https://gabi.xinuos.com/"){ELF} relocatable
object files (that is, the @filepath{.o} files produced by
compilers and assemblers on most Unix-like systems).

The library has no data structure for an object. Instead, an
object is a sequence of calls to the methods of a
@tech(~key: "ELF visitor"){visitor}, one for each section,
symbol, relocation, and so on that the object consists of:
@itemlist(
  @item{the function @rhombus(decode) makes the calls for an
  object file, and a compiler makes those for the object
  that it generates; whereas},

  @item{an @rhombus(ObjectBuilder, ~class) writes the object
  that it is called for as an object file, and a program's
  own subclass of @rhombus(ObjectVisitor, ~class) extracts
  whatever the program needs.})

In particular, a compiler calls the methods of an
@rhombus(ObjectBuilder, ~class) to generate an object file:

@examples(
  ~eval: elf_eval
  ~defn:
    // Defines `answer`, which returns 42.
    def answer_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'aarch64)
      def text:
        b.section(
          ".text",
          ~flags: {#'alloc, #'execinstr},
          ~alignment: 4,
          // mov w0, #42; ret
          ~content: #"\x40\x05\x80\x52\xC0\x03\x5F\xD6")
      def symtab = b.symbol_table(".symtab", ~alignment: 8)
      b.symbol(
        symtab, "answer", ~section: text, ~size: 8,
        ~type: #'func, ~binding: #'global)
      b.finish()
      out.get_bytes()
  ~repl:
    answer_bytes.length()
)

The library interprets the sections that tie an object
together (string tables, symbol tables, relocations, and
section groups), and keeps the contents of all other
sections as uninterpreted bytes.

Only enumerations, such as section types and flags, are
plain data. Many ELF fields hold values from an open-ended
set of constants. Each such field has an enumeration
annotation (e.g. @rhombus(Machine, ~annot)) that names
common values as symbols, but that is also satisfied by any
number which fits the field. Decoding produces a symbol
whenever one is defined, and a number otherwise.

The @rhombusmodname(rhobin/elf) module reexports everything
from the modules that the following sections document, each
of which can also be imported on its own. The modules are in
several packages, so that a program can depend on only the
parts that it uses:
@itemlist(
  @item{@tt{rhobin-elf-decode-lib} has
  @rhombusmodname(rhobin/elf/decode);},

  @item{@tt{rhobin-elf-builder-lib} has
  @rhombusmodname(rhobin/elf/builder);},

  @item{@tt{rhobin-elf-common-lib}, on which those two
  depend, has the others; and},

  @item{@tt{rhobin-elf-lib} has @rhombusmodname(rhobin/elf)
  itself, and depends on all of them.})

@local_table_of_contents()

@include_section("elf/visitors.scrbl")
@include_section("elf/decode.scrbl")
@include_section("elf/builder.scrbl")
@include_section("elf/visitor.scrbl")
@include_section("elf/handle.scrbl")
@include_section("elf/header.scrbl")
@include_section("elf/section.scrbl")
@include_section("elf/symbol.scrbl")

@//=============================================================================
@section(~tag: "elf-unsupported"){Unsupported Features}

The following are not currently supported:
@itemlist(
  @item{Files other than relocatable objects (such as
  executables and shared libraries), and program headers.},

  @item{MIPS64 relocations, which use a nonstandard layout;
  @rhombus(decode) visits a MIPS64 relocation section with
  @rhombus(ObjectVisitor.section), and an
  @rhombus(ObjectBuilder, ~class) rejects
  @rhombus(ObjectVisitor.relocation_section) for a MIPS64
  object.},

  @item{Section-group flags other than @tt{GRP_COMDAT}, and
  nonzero link, info, and entry-size fields of
  @tt{SHT_NOBITS} sections; these are dropped when
  decoding.})
