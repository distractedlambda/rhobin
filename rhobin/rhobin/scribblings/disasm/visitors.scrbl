#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/relocation open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@(def disasm_eval = make_rhombus_eval())

@examples(
  ~eval: disasm_eval
  ~hidden:
    import:
      rhobin/disasm/decode open
      rhobin/disasm/visitor open
      rhobin/elf/builder open
  ~hidden:
    // Defines `greet`, which calls `puts("hello")`.
    def greet_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'aarch64)
      def text:
        b.section(
          ".text", ~flags: {#'alloc, #'execinstr}, ~alignment: 4,
          // adrp x0, 0; add x0, x0, #0; b 0
          ~content: #"\x00\x00\x00\x90\x00\x00\x00\x91\x00\x00\x00\x14")
      def rodata = b.section(".rodata", ~flags: {#'alloc}, ~content: #"hello\0")
      def rela = b.relocation_section(".rela.text", ~alignment: 8)
      def symtab = b.symbol_table(".symtab", ~alignment: 8)
      b.symbol(
        symtab, "greet", ~section: text, ~size: 12,
        ~type: #'func, ~binding: #'global)
      def message:
        b.symbol(
          symtab, "message", ~section: rodata, ~size: 6,
          ~type: #'object, ~binding: #'global)
      def puts = b.symbol(symtab, "puts", ~binding: #'global)
      def rb = b.relocations(rela, symtab, text)
      rb.relocation(0, 275, message) // R_AARCH64_ADR_PREL_PG_HI21
      rb.relocation(4, 277, message) // R_AARCH64_ADD_ABS_LO12_NC
      rb.relocation(8, 282, puts) // R_AARCH64_JUMP26
      rb.finish()
      b.finish()
      out.get_bytes()
)

@title(~tag: "disasm-visitors"){Visitors}

A @deftech(~key: "disassembly visitor"){visitor} is an
instance of @rhombus(ListingVisitor, ~class), whose methods
visit the parts of an object, other than the lines of its
sections; those of each section are visited by the methods
of a @rhombus(SectionVisitor, ~class), which the object's
visitor returns from its @rhombus(ListingVisitor.lines)
method. A subclass needs to override only the methods that
matter to it.

What a method returns stands for the section or symbol that
it visited, and is passed back wherever something refers to
that, including inside a @rhombus(Location, ~class). The
results of other methods are ignored. Each visitor chooses
its own representation, and one that has no use for sections
or symbols can use @rhombus(#false) for everything.

For example, the following visitor finds the calls in an
object's AArch64 code. It represents each symbol by its
name, and each section by whether it is code.

@examples(
  ~eval: disasm_eval
  ~defn:
    class CallFinder(found :: MutableList):
      extends SectionVisitor
      field caller: #false
      override method label(offset, address, symbol):
        caller := symbol
      override method aarch64_instruction(
        offset, address, word, opcode, operands, quirk,
        relocations, refs, target,
      ):
        when opcode == #'bl || opcode == #'b
        | for (ref in refs):
            found.add([caller, ref.expr.symbol])
    class CallLister():
      extends ListingVisitor
      field found :: MutableList: MutableList()
      override method section(name, ~code: code, ~& options):
        code
      override method symbol(name, ~& options): name
      override method lines(section):
        section && CallFinder(found)
      override method finish(): found.snapshot()
  ~repl:
    disassemble(greet_bytes, CallLister())
)

The visitor works for any object format, although ELF and
Mach-O sections and symbols have different properties. Those
are visited with methods of their own, such as
@rhombus(ListingVisitor.elf_symbol) and
@rhombus(ListingVisitor.macho_symbol), but by default, these
call a method that has only what all formats have in common,
such as @rhombus(ListingVisitor.symbol), and return its
result. A visitor can therefore override just the common
methods, or the specific ones if it needs the details. All
other methods do nothing by default, and return
@rhombus(#false).

@//=============================================================================
@section(~tag: "disasm-order"){Order}

A section or symbol is visited before whatever refers to it.
More specifically, the parts of an object are visited in
this order:
@itemlist(
  @item{the target, with
  @rhombus(ListingVisitor.set_target), and for Mach-O, the
  versions that the object is for;},

  @item{all sections, in the object's order, with
  @rhombus(ListingVisitor.section), and then the links
  between ELF sections;},

  @item{all symbols, in the object's order, with
  @rhombus(ListingVisitor.symbol);},

  @item{whatever else refers to symbols: ELF section groups
  and address-significance tables, and Mach-O indirect
  symbols; and},

  @item{the lines of each section, in the order of the
  sections, with @rhombus(ListingVisitor.lines) and the
  methods of the @rhombus(SectionVisitor, ~class) that it
  returns.})

The sections that are visited are those that an assembler
would have to reproduce from assembly: ELF sections with
uninterpreted contents (or none, as for @tt{.bss}), but not
string tables, symbol tables, relocation sections, or
section groups, which merely tie the others together; and
every section of a Mach-O object.

@//=============================================================================
@section(~tag: "disasm-lines"){Lines}

A section consists of @deftech{lines}, which are visited in
order: instructions and data, which together cover all of
its bytes, and labels. There is a label for every symbol
that is defined in the section, except for ELF section,
file, and mapping symbols, and symbols beyond the section's
end; several symbols at the same offset give several labels.
Each line has an offset from the start of its section, and
an address, which is the section's address plus the offset.
(The sections of an ELF object are usually all at address
@rhombus(0).)

The lines of a @tech{code section} are found by decoding it
from each of its @deftech{boundaries} to the next, where the
boundaries are its start, its end, the offsets of its
labels, and the starts and ends of the ranges that the
object marks as data in code. In an ELF object for AArch64,
mapping symbols mark those ranges (@tt{$d} starts data, such
as a jump table or a literal pool, and @tt{$x} starts code
again); in a Mach-O object, @tt{LC_DATA_IN_CODE} entries do.
The bytes of such a range are visited as data, as are any
bytes at the end of a region that do not make up a whole
AArch64 word. Since decoding restarts at every boundary, a
label always starts a line, even if the bytes before it do
not end an instruction.

@margin_note{Data in x86 code is decoded as instructions
(just as @tt{llvm-objdump} decodes it) unless the object
marks it as data. Clang's x86-64 output for Mach-O, for
instance, has jump tables in @tt{__text} without
@tt{LC_DATA_IN_CODE} entries, which therefore appear as
nonsensical instructions; they still reassemble exactly,
however.}

In any other section, the lines are only labels and data.
Every relocation of a section is visited along with the line
whose bytes it applies to.
