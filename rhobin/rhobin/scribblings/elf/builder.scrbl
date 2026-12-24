#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/handle open
      rhobin/elf/symbol open
      rhobin/elf/visitor open
      rhombus open:
        except: Symbol)

@(def elf_eval = make_rhombus_eval())

@examples(
  ~eval: elf_eval
  ~hidden:
    import:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/visitor open
)

@title(~tag: "elf-builders"){Builders}

@docmodule(~open, rhobin/elf/builder)

@doc(
  class ObjectBuilder(out :: Port.Output):
    extends ObjectVisitor
    nonfinal
){
  A visitor that writes the object that it visits to
  @rhombus(out) as an object file, once its
  @rhombus(ObjectVisitor.finish) method is called. It has
  the methods of @rhombus(ObjectVisitor, ~class), of which
  the ones that visit sections and symbols return
  @tech(~key: "ELF handle"){handles}.

  A builder checks its arguments as far as the format
  requires; that is, a method fails with an error if an
  argument is not a section or symbol of the same object, or
  is one of the wrong kind, if a value does not fit in its
  field (which can depend on the class that
  @rhombus(ObjectVisitor.set_header) sets, so that method
  must be called before the others), or if a name contains a
  NUL character. A call that fails adds nothing. Finishing
  fails with an error if a relocation section, section
  group, or table of section indices was visited without
  what it refers to, or if the object has already been
  finished.

  The file has the ELF header, followed by the contents of
  each section in order (aligned as specified), followed by
  the section headers. When the number of sections or the
  index of the section-name table is too large to fit in the
  ELF header, ELF's extended section numbering is used. In a
  string table, each distinct name is stored only once, and
  a name that is a suffix of another shares its storage.

  A builder takes care of the following by itself, so that a
  compiler need not:
  @itemlist(
    @item{In each symbol table, symbols with
    @rhombus(#'local) binding are written before all others,
    as ELF requires. Otherwise, symbols keep the order in
    which they were added.},

    @item{If a symbol table has no string table (see
    @rhombus(ObjectVisitor.set_string_table)), a string
    table named @tt{.strtab} is added at the end of the
    object. All such symbol tables share it, and so do the
    names of sections, unless
    @rhombus(ObjectVisitor.set_section_names) chose another
    table for them.},

    @item{If the names of sections still have no string
    table, and there are any, a string table named
    @tt{.shstrtab} is added.},

    @item{If a symbol is defined in a section whose index is
    too large for the symbol table (@rhombus(0xFF00) or
    more, counting from @rhombus(1)), and the symbol table
    has no table of section indices (see
    @rhombus(ObjectVisitor.symbol_index_table)), one named
    @tt{.symtab_shndx} is added.})

  Fields that follow from other information (such as file
  offsets, entry sizes, and the index of a symbol table's
  first non-local symbol) are computed.

  Copying an object by decoding it with a builder preserves
  everything that a visitor visits, which includes all
  section contents, but @italic{not} the original file
  layout: offsets, padding, and the order of strings within
  string tables may all change. The result is deterministic,
  and copying a copy reproduces it exactly.
}

@doc(
  class RelocationBuilder():
    extends RelocationVisitor
    constructor ~none
){
  A visitor that adds the relocations that it visits to a
  relocation section, which is what an
  @rhombus(ObjectBuilder, ~class) returns from its
  @rhombus(ObjectVisitor.relocations) method. Relocations
  can be added until the object is finished, and
  @rhombus(RelocationVisitor.finish) has no effect.
}

@//=============================================================================
@section(~tag: "elf-editing"){Editing Objects}

To change an object, decode it with a subclass of
@rhombus(ObjectBuilder, ~class) that overrides the methods
for whatever should change, and that calls the overridden
methods with other arguments. For example, the following
builder makes every symbol with a given name hidden:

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
    // Shows the names and visibility of symbols.
    class SymbolPrinter():
      extends ObjectVisitor
      override method symbol(
        table, name, ~visibility: visibility = #'default,
        ~& options,
      ):
        println(name, " ", visibility)
  ~hidden:
    def original:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'aarch64)
      def text = b.section(".text")
      def symtab = b.symbol_table(".symtab", ~alignment: 8)
      for (name in ["answer", "helper"]):
        b.symbol(symtab, name, ~section: text, ~binding: #'global)
      b.finish()
      out.get_bytes()
  ~repl:
    decode(original, SymbolPrinter())
    def out = Port.Output.open_bytes()
    decode(original, Hider(out, #"helper"))
    decode(out.get_bytes(), SymbolPrinter())
)

Things can be added in the same way, such as a section at
the end of @rhombus(ObjectVisitor.finish), before calling
the overridden method. Leaving something out is a matter of
not calling the overridden method, but then nothing else can
refer to it, or the builder fails with an error.

To change relocations, override
@rhombus(ObjectVisitor.relocations) to return a
@rhombus(RelocationVisitor, ~class) that calls the methods
of the one that the overridden method returns.
