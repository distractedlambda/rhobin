#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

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
  as text, in the style of @tt{llvm-objdump}. Each line is
  written when it is visited, and the
  @rhombus(ListingVisitor.finish) method flushes
  @rhombus(out). See @secref("disasm-guide-printing") for
  examples.

  @itemlist(
    @item{@rhombus(relocations) determines whether the
    relocations of each line follow it, as with
    @tt{llvm-objdump -r}. By default, they are left out,
    since the expressions in relocated fields usually say as
    much.},

    @item{@rhombus(aliases) determines whether instructions
    print as their preferred aliases.},

    @item{@rhombus(syntax) determines whether x86
    instructions print in AT&T or Intel syntax. It is
    ignored for AArch64.},

    @item{@rhombus(raw_bytes) determines whether lines have
    the bytes of instructions and data.},

    @item{@rhombus(symbolize) determines whether a relocated
    field prints as an expression, or as the value in place,
    as in @tt{llvm-objdump}.},

    @item{@rhombus(demangle), if it is not @rhombus(#false),
    is a @tech{demangler}, which changes how names appear.})

  The text is @italic{not} meant to be reassembled, since
  instructions print in their readable form, rather than
  exactly. For that, use an
  @rhombus(AssemblyPrinter, ~class).
}

@//=============================================================================
@section(~tag: "disasm-text-format"){Format}

The text of a section begins with a line of the form
@tt{Disassembly of section @italic{name}:}, and then has the
section's @tech{lines} in order:
@itemlist(
  @item{@bold{A label} is a line of its address (as 16
  hexadecimal digits, or 8 for 32-bit x86) and its name in
  angle brackets, after a blank line. A section that has no
  label at its start begins with such a line for the
  section's own name.},

  @item{@bold{An instruction} is a line of its address, its
  bytes (as one word for AArch64, and as a sequence of bytes
  for x86), its mnemonic, and its operands. A relocated
  field is replaced by its expression, such as
  @tt{:got_lo12:ext_var} or @tt{ext_fn@"@"PLT}, where
  @tt{llvm-objdump} would print the value in place (usually
  zero).},

  @item{@bold{Data} for AArch64 is a line of @tt{.word} for
  each full word, and of @tt{.byte} for each byte that
  remains. For x86, it is a line of @tt{.byte} for each
  eight bytes, or fewer at the end.},

  @item{@bold{A relocation}, if relocations are shown, is a
  line of its address, its type, its symbol (or @tt{*ABS*}
  without one), and its addend, as in @tt{R_AARCH64_CALL26
  helper+0x8}. It comes after the instruction or data that
  it applies to.})

A scattered relocation, of 32-bit x86 Mach-O, has the
address that it refers to in place of a symbol and addend,
and less the subtracted address, if any. Each is relative to
the nearest preceding label, as in
@tt{GENERIC_RELOC_SECTDIFF _counter-(_classify+0xb)}.

@//=============================================================================
@section(~tag: "disasm-text-locations"){Names of Locations}

A comment after an instruction names its PC-relative target,
if no relocation applies to that. For example,
@tt{<classify+0x30>} is a location relative to the label
@tt{classify}. The comment of an x86 RIP-relative memory
operand also gives the target's address, as in @tt{# 0x48
<table+0x8>}.

A location is named relative to the nearest label at or
before it. If several labels are there, the text uses the
one that is most likely the name of something in the source
program. It prefers:
@itemlist(
  ~style: #'ordered,
  @item{a symbol that a compiler would write over an
  assembler's temporary symbol, such as @tt{.Ltmp3} for ELF,
  or @tt{ltmp0} or @tt{l_.str} for Mach-O;},

  @item{a global symbol over a local one; and},

  @item{a symbol with a type, of a function or an object,
  over one without.})

If there is no such label, the name is relative to the start
of the section. A location outside raw code is relative to
the nearest symbol at or before it, or if there is none, an
address.

The expression of a section-relative relocation names the
section itself in an ELF object, as in @tt{.rodata+0x10}. In
a Mach-O object, it names the location in the same way as a
comment.
