#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/command open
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

@title(~tag: "macho-builders"){Builders}

@docmodule(~open, rhobin/macho/builder)

@doc(
  class ObjectBuilder(out :: Port.Output):
    extends ObjectVisitor
    nonfinal
){
  A @tech(~key: "Mach-O visitor"){visitor} that writes an
  object. Its methods return
  @tech(~key: "Mach-O handle"){handles} to the segments,
  sections, and symbols that they add, and its
  @rhombus(ObjectVisitor.finish) method writes the object to
  @rhombus(out) and flushes it. Nothing is written before
  that, since the start of the file depends on everything
  else.

  A handle has no number until the object is finished.
  Therefore, sections can be added to any segment at any
  time, and the builder can supply some things that are
  tedious for a compiler:
  @itemlist(
    @item{If there is a dynamic symbol table, symbols are
    put in the order that it needs (see
    @rhombus(ObjectVisitor.dynamic_symbol_table)), and
    otherwise stay in the order in which they were added.
    The order does not change if it is already a suitable
    one, as it is when decoding.},

    @item{If there are symbols, but
    @rhombus(ObjectVisitor.symbol_table) has not been
    called, then the commands for the symbol table and for
    the dynamic symbol table (unless that has been called
    for) are added after all others. Similarly, a command
    for the dynamic symbol table is added if a section has
    indirect symbols.})

  @examples(
    ~eval: macho_eval
    ~defn:
      // Defines `_table`, an array of pointers to functions.
      fun define_table(b :: ObjectBuilder, names :: List):
        def size = 8 * names.length()
        def data:
          b.section(
            b.segment(), "__DATA", "__const",
            ~alignment: 8, ~content: Bytes.make(size))
        b.symbol("_table", ~section: data, ~external: #true)
        def rb = b.relocations(data)
        for (name in names, i in 0 ..):
          def f = b.symbol(name, ~external: #true)
          // X86_64_RELOC_UNSIGNED, of 2 ** 3 bytes
          rb.symbol_relocation(8 * i, 0, 3, f)
    ~repl:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'x86_64, ~cpu_subtype: 3)
      define_table(b, ["_open", "_close"])
      b.finish()
      out.get_bytes().length()
  )

  A method fails with an error if its arguments do not suit
  Mach-O, such as when a handle belongs to another object,
  when a value does not fit in its field (which may depend
  on whether the object is a 32-bit or 64-bit one), when a
  name contains a NUL character, or when a section or
  segment name is longer than 16 bytes. A call that fails
  adds nothing. The @rhombus(ObjectVisitor.finish) method
  fails if a section of symbol pointers or stubs lacks
  indirect symbols, if a symbol is defined in a section
  after the first 255, if the addresses of a segment's
  sections extend past the end of the address space, or if
  the file would be larger than 4 GiB. It is an error to add
  anything before the header (see
  @rhombus(ObjectVisitor.set_header)) or after the object is
  finished.

  The file consists of the Mach-O header and load commands,
  followed by the contents of each section in order (aligned
  as specified, up to the size of a pointer), followed by
  the relocations of each section, the data of each command
  added with @rhombus(ObjectVisitor.link_edit_data), the
  indirect symbol table, the symbol table, and the string
  table.

  A subclass can override methods to change an object while
  copying it; see @secref("macho-editing").
}

@doc(
  class RelocationBuilder():
    extends RelocationVisitor
    constructor ~none
){
  The @tech(~key: "Mach-O visitor"){visitor} that the
  @rhombus(ObjectVisitor.relocations) method of an
  @rhombus(ObjectBuilder, ~class) returns, which adds
  relocations to a section, after those that the section
  already has. Its @rhombus(RelocationVisitor.finish) method
  does nothing, and need not be called.
}
