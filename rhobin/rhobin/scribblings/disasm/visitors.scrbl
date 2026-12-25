#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/relocation open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@title(~tag: "disasm-visitors"){Visitor Conventions}

A @deftech(~key: "disassembly visitor"){visitor} is an
instance of @rhombus(ListingVisitor, ~class), whose methods
visit the parts of an object or of raw code. The lines of
each section are visited by a
@rhombus(SectionVisitor, ~class), which
@rhombus(ListingVisitor.lines) returns.

This section describes what all of their methods have in
common.

@//=============================================================================
@section(~tag: "disasm-visitor-results"){Results}

By default, a method does nothing and returns
@rhombus(#false), with these exceptions:
@itemlist(
  @item{The @rhombus(finish, ~datum) methods return
  @rhombus(#void).},

  @item{A method that is specific to an object format can
  call one that is not (see
  @secref("disasm-visitor-formats")).})

What a method returns for a section or symbol stands for it,
and is passed back wherever something refers to that,
including inside a @rhombus(Location, ~class). For example,
the result of @rhombus(ListingVisitor.symbol) is what
@rhombus(SectionVisitor.label) later receives for that
symbol's label.

The results of other methods are ignored, other than those
of @rhombus(ListingVisitor.lines) and
@rhombus(ListingVisitor.finish).

Each visitor chooses its own representation of sections and
symbols. One that has no use for them can use
@rhombus(#false) for everything.

@//=============================================================================
@section(~tag: "disasm-visitor-checks"){Arguments}

The annotation of a method's argument is what the printers
require, and what @rhombus(disassemble) and
@rhombus(disassemble_raw) pass. The methods of
@rhombus(ListingVisitor, ~class) and
@rhombus(SectionVisitor, ~class) themselves accept anything.

An argument without an annotation is usually what the
visitor returned for a section or symbol.

Although many keyword arguments have defaults,
@rhombus(disassemble) and @rhombus(disassemble_raw) always
pass every argument that a method is shown with. A method
that overrides one can therefore leave out the defaults, and
ignore the arguments that it does not need with
@rhombus(~& options, ~datum).

Names are byte strings, exactly as they are in the object,
and without demangling or quoting, which are up to the
printers.

@//=============================================================================
@section(~tag: "disasm-visitor-formats"){Methods for Object Formats}

ELF and Mach-O objects differ in what their headers,
sections, and symbols consist of, so each format has methods
of its own for those, such as
@rhombus(ListingVisitor.elf_symbol) and
@rhombus(ListingVisitor.macho_symbol). By default, each
calls a method that has only what all formats have in
common, such as @rhombus(ListingVisitor.symbol), and returns
its result.

A visitor can therefore override just the common methods, to
work for any format, or the specific ones, if it needs the
details. Raw code is visited with the common methods
themselves.

@//=============================================================================
@section(~tag: "disasm-order"){Order}

A section or symbol is visited before whatever refers to it.
More specifically, the parts of an object are visited in
this order:
@itemlist(
  ~style: #'ordered,
  @item{the target, and for Mach-O, the versions of the
  platforms that the object is for;},

  @item{all sections, in the object's order, and then the
  links between ELF sections;},

  @item{all symbols, in the object's order;},

  @item{whatever else refers to symbols: ELF section groups
  and address-significance tables, and Mach-O indirect
  symbols; and},

  @item{the @tech{lines} of each section, in the order of
  the sections.})

The sections that are visited are those that an assembler
would have to reproduce from assembly. They are:
@itemlist(
  @item{for ELF, sections with uninterpreted contents or
  with none (such as @tt{.bss}), but not string tables,
  symbol tables, relocation sections, or section groups,
  which merely tie the others together; and},

  @item{for Mach-O, every section.})

@//=============================================================================
@section(~tag: "disasm-lines"){Lines}

A section consists of @deftech{lines}, which are visited in
order. Each has an offset from the start of its section, and
an address, which is the section's address plus the offset.
(The sections of an ELF object are usually all at address
@rhombus(0).) The lines are:
@itemlist(
  @item{@bold{Instructions and data}, which together cover
  all of the section's bytes. Each comes with the
  relocations that apply to its bytes.},

  @item{@bold{Labels}, one for every symbol that is defined
  in the section. Several symbols at the same offset give
  several labels. There is none for an ELF section, file, or
  mapping symbol, or for a symbol beyond the section's
  end.})

A @deftech{code section} is one whose bytes are decoded as
instructions (see @rhombus(disassemble)). In any other
section, the lines are only labels and data.

Decoding a code section starts afresh at each of its
@deftech{boundaries}, which are:
@itemlist(
  @item{the section's start and end;},

  @item{the offsets of its labels; and},

  @item{the starts and ends of the ranges that the object
  marks as data in code.})

A label thus always starts a line, even if the bytes before
it do not end an instruction.

Objects mark data in code, such as a jump table or a literal
pool, in different ways. In an ELF object for AArch64,
mapping symbols do so: @tt{$d} starts data, and @tt{$x}
starts code again. In a Mach-O object, @tt{LC_DATA_IN_CODE}
entries do. The bytes in such a range are visited as data,
as are any bytes before a boundary that do not make up a
whole AArch64 word.

Data in x86 code that the object does not mark is decoded as
instructions, just as @tt{llvm-objdump} decodes it. In
Clang's x86-64 output for Mach-O, for instance, jump tables
in @tt{__text} have no @tt{LC_DATA_IN_CODE} entries, and
therefore appear as nonsensical instructions. They still
reassemble exactly, however.
