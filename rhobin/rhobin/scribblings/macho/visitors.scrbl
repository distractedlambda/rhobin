#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/command open
      rhobin/macho/decode open
      rhobin/macho/header open
      rhobin/macho/symbol open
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

@title(~tag: "macho-visitors"){Visitors}

A @deftech(~key: "Mach-O visitor"){visitor} is an instance
of @rhombus(ObjectVisitor, ~class), whose methods visit the
parts of an object, other than relocations; those of each
section are visited by the methods of a
@rhombus(RelocationVisitor, ~class), which the object's
visitor returns from its
@rhombus(ObjectVisitor.relocations) method. By default,
every method does nothing and returns @rhombus(#false), so a
subclass needs to override only the ones that matter to it.

What a method returns stands for the segment, section, or
symbol that it visited, and is passed back wherever
something refers to that; for example, the result of
@rhombus(ObjectVisitor.section) is what
@rhombus(ObjectVisitor.symbol) later receives as the
@rhombus(section, ~datum) of a symbol that the section
defines. The results of other methods are ignored. Each
visitor chooses its own representation: for a builder, it is
a @tech(~key: "Mach-O handle"){handle}, and for a visitor
that has no use for references, it can be @rhombus(#false)
for everything.

For example, the following visitor finds the symbols that
each section's relocations refer to. It represents sections
and symbols by their names.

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
)

Passing it to @rhombus(decode), along with an object whose
code calls @tt{_puts}:

@examples(
  ~eval: macho_eval
  ~defn:
    def call_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'arm64)
      def text:
        b.section(
          b.segment(), "__TEXT", "__text",
          ~attributes: {#'pure_instructions},
          ~content: #"\0\0\0\x14") // b _puts
      b.symbol("_f", ~section: text, ~external: #true)
      def puts = b.symbol("_puts", ~external: #true)
      def rb = b.relocations(text)
      rb.symbol_relocation(0, 2, 2, puts, #true) // ARM64_RELOC_BRANCH26
      b.finish()
      out.get_bytes()
  ~repl:
    decode(call_bytes, ReferenceFinder())
)

@//=============================================================================
@section(~tag: "macho-order"){Order}

Since the arguments of a method are the results of other
calls, a thing is visited before whatever refers to it. More
specifically, @rhombus(decode) visits the parts of an object
in this order:
@itemlist(
  @item{the header, by
  @rhombus(ObjectVisitor.set_header);},

  @item{the @tech{load commands}, in the order of the file,
  each segment command followed by the sections in it;},

  @item{the entries of the symbol table, in order;},

  @item{the indirect symbols of each section that has any;},

  @item{the relocations of each section that has any; and},

  @item{the end of the object, by
  @rhombus(ObjectVisitor.finish).})

A builder needs the header first, but otherwise accepts any
order in which a thing comes before what refers to it. In
particular, a compiler can add to several sections'
relocations, or add symbols, as it goes.

@//=============================================================================
@section(~tag: "macho-editing"){Editing an Object}

To change an object, decode it with a subclass of
@rhombus(ObjectBuilder, ~class) that overrides the methods
for whatever should change, and that passes everything on to
the overridden methods of the builder. A method that returns
without doing so leaves something out, which is possible as
long as nothing that remains refers to that. For example,
this gives every external symbol another name:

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
    def out = Port.Output.open_bytes()
    decode(call_bytes, Prefixer(out))
    decode(out.get_bytes(), ReferenceFinder())
)

@//=============================================================================
@section(~tag: "macho-names"){Names and Other Values}

Names (of symbols, sections, and segments) and linker
options are byte strings rather than strings, since Mach-O
gives them no particular encoding (in particular, it does
not require them to be UTF-8). A visitor always receives an
@rhombus(ImmutableBytes, ~annot) from @rhombus(decode),
exactly as it is in the file. For convenience, however,
wherever an annotation below says
@rhombus(Bytes || ReadableString, ~annot), the builder
accepts a mutable byte string (which it copies) or a string
(which it encodes as UTF-8), too. Similarly, the contents of
sections and commands are always an
@rhombus(ImmutableBytes, ~annot) from @rhombus(decode), but
the builder also accepts (and copies) a mutable byte string.

Many Mach-O fields hold values from an open-ended set of
constants. Each such field has an enumeration annotation
(e.g. @rhombus(CpuType, ~annot)) that names common values as
symbols, but that is also satisfied by any number which fits
the field. Decoding produces a symbol whenever one is
defined, and a number otherwise; the builder treats a number
that has a symbol just like that symbol.

@//=============================================================================
@section(~tag: "macho-unsupported"){What Is Not Preserved or Supported}

Decoding an object with an @rhombus(ObjectBuilder, ~class)
preserves everything that a visitor is told, which includes
all section contents, but @italic{not} necessarily the
original file layout: offsets and padding may change, as may
the order of strings within the string table. (For objects
produced by LLVM, however, the result is typically identical
to the original file.) Building an object is deterministic,
and decoding what a builder wrote with another builder
always gives the same file.

Fields that follow from other information (such as file
offsets, sizes, counts, the extent of each segment, the
ranges of the dynamic symbol table, and each section's index
into the indirect symbol table) are not visited, and are
computed by the builder. Neither is the string table, which
the builder makes from the names of symbols.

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
