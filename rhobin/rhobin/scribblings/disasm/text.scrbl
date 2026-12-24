#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/demangle open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@(def disasm_eval = make_rhombus_eval())

@examples(
  ~eval: disasm_eval
  ~hidden:
    import:
      rhobin/disasm/decode open
      rhobin/disasm/text open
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

@title(~tag: "disasm-text"){Text}

@docmodule(~open, rhobin/disasm/text)

@doc(
  class ListingPrinter():
    extends ListingVisitor
    constructor (
      out :: Port.Output,
      ~relocations: relocations :: Any.to_boolean = #false,
      ~aliases: aliases :: Any.to_boolean = #true,
      ~syntax: syntax :: Any.of(#'att, #'intel) = #'att,
      ~raw_bytes: raw_bytes :: Any.to_boolean = #true,
      ~symbolize: symbolize :: Any.to_boolean = #true,
      ~demangle: demangle :: maybe(Function.of_arity(1)) = #false)
){
  A @tech(~key: "disassembly visitor"){visitor} that writes
  the @tech{code sections} that it visits to @rhombus(out)
  as text. Each line is written when it is visited, and
  @rhombus(ListingVisitor.finish) flushes @rhombus(out).

  If @rhombus(relocations) is true, each line is followed by
  the lines of its relocations, as with @tt{llvm-objdump
  -r} (and @tt{-r} on the
  @seclink("disasm-command-line"){command line}); by
  default, they are left out, since the expressions in
  relocated fields usually say as much. The
  @rhombus(aliases) and @rhombus(syntax) are those of the
  instruction-set libraries' printers, so that
  @rhombus(aliases) determines whether instructions print as
  their preferred aliases, and @rhombus(syntax) determines
  whether x86 instructions print in AT&T or Intel syntax
  (and is ignored for AArch64). If @rhombus(raw_bytes) is
  false, lines leave out the bytes of instructions and data.
  If @rhombus(symbolize) is false, relocated fields print as
  the values in place, as they do in @tt{llvm-objdump},
  rather than as expressions. The @rhombus(demangle)
  function, if any, is a @tech{demangler}, which changes how
  names appear (see @secref("disasm-demangling")).

  Instructions print in their readable form (rather than
  exactly), so the text is @italic{not} meant to be
  reassembled; for that, use an
  @rhombus(AssemblyPrinter, ~class).

  The following examples print the object from the start of
  @secref("disasm"):

  @examples(
    ~eval: disasm_eval
    ~repl:
      disassemble(
        greet_bytes,
        ListingPrinter(
          Port.Output.current(),
          ~symbolize: #false,
          ~relocations: #true))
      disassemble(
        greet_bytes,
        ListingPrinter(Port.Output.current(), ~raw_bytes: #false))
  )
}

The text resembles the output of @tt{llvm-objdump -d} (or
@tt{llvm-objdump -d -r}, with relocations), and shows only
the @tech{code sections} of an object. Each begins with a
@tt{Disassembly of section @italic{name}:} line, and then
presents the section's @tech{lines} in order:
@itemlist(
  @item{A label is a line of its address (as 16 hexadecimal
  digits, or 8 for 32-bit x86) and its name in angle
  brackets, after a blank line. A section that has no label
  at its start begins with such a line for the section's own
  name instead.},

  @item{An instruction is a line of its address, its bytes
  (as one word for AArch64, and as a sequence of bytes for
  x86), its mnemonic, and its operands, separated by tabs.
  A relocated field is replaced by its expression, such as
  @tt{:got_lo12:ext_var} or @tt{ext_fn@"@"PLT}, where
  @tt{llvm-objdump} would print the value in place (usually
  zero). An instruction's PC-relative target that is not
  relocated is followed by a comment, such as
  @tt{<classify+0x30>}, which names its location relative to
  the nearest preceding label; the comment of an x86
  RIP-relative memory operand also gives the target's
  address, as in @tt{# 0x48 <table+0x8>}.},

  @item{Data is a line of @tt{.word} for each full word, and
  of @tt{.byte} for each byte that remains, for AArch64, and
  a line of @tt{.byte} for each eight bytes (or fewer, at
  the end) for x86.},

  @item{A relocation, if relocations are shown, is a line
  after the instruction or data that it applies to, which
  gives its address, its type, and its symbol (or @tt{*ABS*}
  without one) and addend, as in @tt{R_AARCH64_CALL26
  helper+0x8}; for a scattered relocation (of 32-bit x86
  Mach-O), it instead gives the address that the relocation
  refers to, and the subtracted address if any, each
  relative to the nearest preceding label, as in
  @tt{GENERIC_RELOC_SECTDIFF _counter-(_classify+0xb)}.})

Where several labels share a location, the comments that
name it use the one that is most likely the name of
something in the source program, preferring a symbol that a
compiler would write over an assembler's temporary symbol
(such as @tt{.Ltmp3} for ELF, or @tt{ltmp0} or @tt{l_.str}
for Mach-O), a global symbol over a local one, and a symbol
with a type (of a function or an object) over one without.
In an ELF object, a section-relative relocation's expression
names the section itself, as in @tt{.rodata+0x10}; in a
Mach-O object, it names the location's label instead.
