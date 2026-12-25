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
    import rhobin/macho open
)

@title(~tag: "macho-guide"){Mach-O Guide}

This guide introduces the library by example.
@secref("macho-reference") has the details.

@//=============================================================================
@section(~tag: "macho-guide-writing"){Writing an Object}

To generate an object file, make an
@rhombus(ObjectBuilder, ~class), and call a method for each
part of the object, starting with the header. A method
returns a @tech(~key: "Mach-O handle"){handle} to what it
adds, which later calls use to refer to it. Nothing is
written until @rhombus(finish, ~datum) is called.

The following makes an object that defines a function
@tt{_answer}, whose code is @tt{mov w0, #42; ret}. As usual
for a relocatable object, a single segment without a name
holds all of its sections:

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
          ~content: #"\x40\x05\x80\x52\xC0\x03\x5F\xD6")
      b.build_version(#'macos, Version(13))
      b.symbol("_answer", ~section: text, ~external: #true)
      b.finish()
      out.get_bytes()
  ~repl:
    answer_bytes.length()
)

The builder supplies the symbol tables' load commands, the
string table, and whatever else follows from the calls.

Where a section's contents depend on a symbol's address, add
a relocation. The @rhombus(ObjectVisitor.relocations) method
returns a builder for those of a section. The following
function adds a table of pointers to other functions, which
the object leaves undefined. Each relocation has the type 0
(@tt{X86_64_RELOC_UNSIGNED}) and the length 3, for
2@superscript{3} bytes:

@examples(
  ~eval: macho_eval
  ~defn:
    fun define_table(b :: ObjectBuilder, names :: List):
      def data:
        b.section(
          b.segment(), "__DATA", "__const",
          ~alignment: 8,
          ~content: Bytes.make(8 * names.length()))
      b.symbol("_table", ~section: data, ~external: #true)
      def rb = b.relocations(data)
      for (name in names, i in 0 ..):
        def f = b.symbol(name, ~external: #true)
        rb.symbol_relocation(8 * i, 0, 3, f)
  ~defn:
    def table_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'x86_64, ~cpu_subtype: 3)
      define_table(b, ["_open", "_close"])
      b.finish()
      out.get_bytes()
  ~repl:
    table_bytes.length()
)

@//=============================================================================
@section(~tag: "macho-guide-reading"){Extracting Information from an Object}

To read an object, define a subclass of
@rhombus(ObjectVisitor, ~class) that overrides the methods
for the parts that matter, and pass an instance to
@rhombus(decode). For example, the following visitor prints
the name and value of each symbol:

@examples(
  ~eval: macho_eval
  ~defn:
    class SymbolPrinter():
      extends ObjectVisitor
      override method symbol(name, ~value: value = 0, ~& options):
        println(name, value)
  ~repl:
    decode(answer_bytes, SymbolPrinter())
    decode(table_bytes, SymbolPrinter())
)

Whatever a method returns for a segment, section, or symbol
is passed back wherever something refers to that. The
following visitor uses this to find the symbols that each
section's relocations refer to: it represents sections and
symbols by their names. Its
@rhombus(relocations, ~datum) method returns another
visitor, for the relocations of one section, and the result
of @rhombus(finish, ~datum) is that of @rhombus(decode).

@examples(
  ~eval: macho_eval
  ~defn:
    class References(names :: MutableSet):
      extends RelocationVisitor
      override method symbol_relocation(
        offset, type, length, symbol, pc_relative = #false,
      ):
        names.add(symbol)
    class ReferenceFinder():
      extends ObjectVisitor
      field found :: MutableMap: MutableMap{}
      override method section(
        segment, segment_name, name, ~& options,
      ):
        name
      override method symbol(name, ~& options):
        name
      override method relocations(section):
        found[section] := MutableSet{}
        References(found[section])
      override method finish():
        for Map (values(name, refs :: MutableSet) in found):
          values(name, refs.snapshot())
  ~repl:
    decode(table_bytes, ReferenceFinder())
    decode(answer_bytes, ReferenceFinder())
)

@//=============================================================================
@section(~tag: "macho-guide-editing"){Editing an Object}

Decoding an object with an @rhombus(ObjectBuilder, ~class)
copies it. To change it on the way, use a subclass of
@rhombus(ObjectBuilder, ~class) that overrides the methods
for whatever should change, and that calls the overridden
methods with other arguments. For example, the following
builder adds a prefix to the name of every external symbol:

@examples(
  ~eval: macho_eval
  ~defn:
    class Prefixer():
      extends ObjectBuilder
      override method symbol(
        name, ~external: external = #false, ~& options,
      ):
        super.symbol(
          if external | #"_my" ++ name | name,
          ~external: external,
          ~& options)
  ~repl:
    def edited = Port.Output.open_bytes()
    decode(table_bytes, Prefixer(edited))
    decode(edited.get_bytes(), SymbolPrinter())
)

Other changes work similarly:
@itemlist(
  @item{To add something, such as a section, call the
  methods that add it before some overridden method, such as
  @rhombus(ObjectVisitor.finish).},

  @item{To leave something out, do not call the overridden
  method. Nothing else can refer to it then, or the builder
  fails with an error.},

  @item{To change relocations, override
  @rhombus(ObjectVisitor.relocations) to return a
  @rhombus(RelocationVisitor, ~class) that calls the methods
  of the one that the overridden method returns.})
