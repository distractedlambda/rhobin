#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/visitor open
      rhombus open)

@(def elf_eval = make_rhombus_eval())

@examples(
  ~eval: elf_eval
  ~hidden:
    import rhobin/elf open
)

@title(~tag: "elf-guide"){ELF Guide}

This guide introduces the library by example.
@secref("elf-reference") has the details.

@//=============================================================================
@section(~tag: "elf-guide-writing"){Writing an Object}

To generate an object file, make an
@rhombus(ObjectBuilder, ~class), and call a method for each
part of the object, starting with its header. A method that
adds a section or symbol returns a
@tech(~key: "ELF handle"){handle} to it, which serves as an
argument of later calls. The following makes an AArch64
object that defines a function @tt{answer}, whose code is
@tt{mov w0, #42} and @tt{ret}:

@examples(
  ~eval: elf_eval
  ~defn:
    def answer_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'aarch64)
      def text:
        b.section(
          ".text",
          ~flags: {#'alloc, #'execinstr},
          ~alignment: 4,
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

The builder adds the string table that holds the names of
the section and symbol by itself.

Relocations have a section of their own, and are added
through the visitor that
@rhombus(ObjectVisitor.relocations) returns. The code in the
following object is a single branch to @tt{puts}, which the
object does not define. The branch has a relocation of type
282, which is @tt{R_AARCH64_JUMP26}:

@examples(
  ~eval: elf_eval
  ~defn:
    def call_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'aarch64)
      def text:
        b.section(
          ".text",
          ~flags: {#'alloc, #'execinstr},
          ~alignment: 4,
          ~content: #"\x00\x00\x00\x14")
      def rela = b.relocation_section(".rela.text", ~alignment: 8)
      def symtab = b.symbol_table(".symtab", ~alignment: 8)
      def puts = b.symbol(symtab, "puts", ~binding: #'global)
      def rb = b.relocations(rela, symtab, text)
      rb.relocation(0, 282, puts)
      rb.finish()
      b.finish()
      out.get_bytes()
)

@//=============================================================================
@section(~tag: "elf-guide-reading"){Extracting Information from an Object}

To read an object, define a subclass of
@rhombus(ObjectVisitor, ~class) that overrides the methods
for the parts that matter, and pass an instance to
@rhombus(decode). Whatever a method returns for a section or
symbol is passed back wherever something refers to it.

For example, the following visitor lists the relocations of
an object. It represents each section and symbol by its
name, so its relocation visitor receives the names of the
section that a relocation applies to and of the symbol that
it refers to.

@examples(
  ~eval: elf_eval
  ~defn:
    class TargetLister(target, found :: MutableList):
      extends RelocationVisitor
      override method relocation(offset, type, symbol, addend):
        found.add([target, offset, type, symbol, addend])
    class RelocationLister():
      extends ObjectVisitor
      field found :: MutableList: MutableList()
      override method section(name, ~& options): name
      override method symbol(table, name, ~& options): name
      override method relocations(section, symbol_table, target):
        TargetLister(target, found)
      override method finish(): found.snapshot()
)

Here is its result for the object that branches to
@tt{puts}:

@examples(
  ~eval: elf_eval
  ~repl:
    decode(call_bytes, RelocationLister())
)

@//=============================================================================
@section(~tag: "elf-guide-editing"){Editing an Object}

Decoding an object with an @rhombus(ObjectBuilder, ~class)
copies it. To change the object on the way, use a subclass
that overrides the methods for whatever should change, and
that calls the overridden methods with other arguments. For
example, the following builder makes every symbol with a
given name hidden:

@examples(
  ~eval: elf_eval
  ~defn:
    class Hider(hidden_name :: Bytes):
      extends ObjectBuilder
      override method symbol(
        table, name, ~visibility: visibility = #'default,
        ~& options,
      ):
        super.symbol(
          table, name,
          ~visibility:
            if name == hidden_name | #'hidden | visibility,
          ~& options)
)

To see its effect, define a visitor that prints the names
and visibility of symbols, and decode both the original
object and the edited one with it:

@examples(
  ~eval: elf_eval
  ~defn:
    class SymbolPrinter():
      extends ObjectVisitor
      override method symbol(
        table, name, ~visibility: visibility = #'default,
        ~& options,
      ):
        println(name, " ", visibility)
  ~repl:
    decode(answer_bytes, SymbolPrinter())
    def out = Port.Output.open_bytes()
    decode(answer_bytes, Hider(out, #"answer"))
    decode(out.get_bytes(), SymbolPrinter())
)

Other changes work in the same way:
@itemlist(
  @item{To add something, such as a section, override
  @rhombus(ObjectVisitor.finish) to add it before calling
  the overridden method.},

  @item{To leave something out, do not call the overridden
  method for it. Nothing else can refer to it then, or the
  builder fails with an error.},

  @item{To change relocations, override
  @rhombus(ObjectVisitor.relocations) to return a
  @rhombus(RelocationVisitor, ~class) that calls the methods
  of the one that the overridden method returns.})
