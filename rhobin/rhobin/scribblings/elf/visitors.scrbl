#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/symbol open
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

@title(~tag: "elf-visitors"){Visitors}

A @deftech(~key: "ELF visitor"){visitor} is an instance of
@rhombus(ObjectVisitor, ~class), whose methods visit the
parts of an object, other than relocations; those of each
section are visited by the methods of a
@rhombus(RelocationVisitor, ~class), which the object's
visitor returns from its @rhombus(ObjectVisitor.relocations)
method. By default, every method does nothing and returns
@rhombus(#false), so a subclass needs to override only the
ones that matter to it.

What a method returns stands for the section or symbol that
it visited, and is passed back wherever something refers to
that; that is, the result of @rhombus(ObjectVisitor.section)
for a @tt{.text} section is what
@rhombus(ObjectVisitor.symbol) later receives as the
@rhombus(~section) of a symbol that is defined there. The
results of other methods are ignored. Each visitor chooses
its own representation: for a builder, it is a
@tech(~key: "ELF handle"){handle}, and for a visitor that
has no use for sections or symbols, it can be
@rhombus(#false) for everything.

For example, the following visitor lists the relocations of
an object, with the names of the sections that they apply to
and of the symbols that they refer to. It represents each
section and symbol by its name.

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

Passing it to @rhombus(decode), along with an object that
has a call of @tt{puts}:

@examples(
  ~eval: elf_eval
  ~defn:
    def call_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'aarch64)
      def text:
        b.section(
          ".text", ~flags: {#'alloc, #'execinstr}, ~alignment: 4,
          // b .
          ~content: #"\x00\x00\x00\x14")
      def rela = b.relocation_section(".rela.text", ~alignment: 8)
      def symtab = b.symbol_table(".symtab", ~alignment: 8)
      def puts = b.symbol(symtab, "puts", ~binding: #'global)
      def rb = b.relocations(rela, symtab, text)
      rb.relocation(0, 282, puts) // R_AARCH64_JUMP26
      rb.finish()
      b.finish()
      out.get_bytes()
  ~repl:
    decode(call_bytes, RelocationLister())
)

@//=============================================================================
@section(~tag: "elf-order"){Order}

A section or symbol is visited before whatever refers to it.
Since sections can refer to each other in any order, all
sections are visited first, and what they refer to is
visited by other methods, later. More specifically,
@rhombus(decode) visits the parts of an object in this
order:
@itemlist(
  @item{the header, with
  @rhombus(ObjectVisitor.set_header);},

  @item{all sections, in the order of the file (without the
  ``null'' section that comes first in ELF), each with the
  method for its kind;},

  @item{the references between sections, with
  @rhombus(ObjectVisitor.set_section_names),
  @rhombus(ObjectVisitor.set_link),
  @rhombus(ObjectVisitor.set_string_table), and
  @rhombus(ObjectVisitor.set_symbol_table);},

  @item{the symbols of each symbol table, in order (without
  the ``null'' symbol), with
  @rhombus(ObjectVisitor.symbol);},

  @item{the contents of section groups, with
  @rhombus(ObjectVisitor.set_group); and},

  @item{the relocations of each relocation section, with
  @rhombus(ObjectVisitor.relocations) and the methods of the
  @rhombus(RelocationVisitor, ~class) that it returns.})

An @rhombus(ObjectBuilder, ~class) does not require exactly
this order: other than that the header comes first, a
compiler can visit things in any order in which something is
visited before what refers to it, and can add the
relocations of several sections at the same time.

@//=============================================================================
@section(~tag: "elf-names"){Names}

Names are byte strings rather than strings, since ELF gives
them no particular encoding (in particular, it does not
require them to be UTF-8). A visitor always receives an
@rhombus(ImmutableBytes, ~annot) from @rhombus(decode),
exactly as it is in the file, which is @rhombus(#"") for a
section or symbol without a name. For convenience, however,
wherever an annotation below says
@rhombus(Bytes || ReadableString, ~annot), a builder accepts
a mutable byte string (which it copies) or a string (which
it encodes as UTF-8), too.

String tables are not visited as such. Instead, a section or
symbol is visited with its name, and the contents of a
string table are whichever names belong in it.
