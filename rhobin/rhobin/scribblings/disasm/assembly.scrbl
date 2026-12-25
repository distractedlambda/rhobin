#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@title(~tag: "disasm-assembly"){Assembly}

@docmodule(~open, rhobin/disasm/assembly)

@doc(
  class AssemblyPrinter():
    extends ListingVisitor
    constructor (
      out :: Port.Output,
      ~aliases: aliases :: Any.to_boolean = #true,
      ~syntax: syntax :: Any.of(#'att, #'intel) = #'att)
){
  A @tech(~key: "disassembly visitor"){visitor} whose
  @rhombus(ListingVisitor.finish) method writes all of the
  sections that it visited to @rhombus(out) as assembly, and
  flushes @rhombus(out). Until then, the printer keeps
  everything, since the assembly of a line can depend on any
  other part of the object.

  @itemlist(
    @item{@rhombus(aliases) determines whether instructions
    print as their preferred aliases.},

    @item{@rhombus(syntax) determines whether x86
    instructions print in AT&T or Intel syntax. In the
    latter case, the assembly begins with @tt{.intel_syntax
    noprefix}. The argument is ignored for AArch64.})

  See @secref("disasm-guide-reassembling") for an example.
}

@doc(
  property (ap :: AssemblyPrinter).triple :: String
){
  An LLVM target triple for assembling the assembly, once
  the printer has visited the target:

  @table(
    [@elem{Disassembled}, @elem{AArch64}, @elem{x86-64}, @elem{32-bit x86}],
    [@elem{ELF object}, @tt{aarch64-linux-gnu}, @tt{x86_64-linux-gnu}, @tt{i386-linux-gnu}],
    [@elem{Mach-O object}, @tt{arm64-apple-macos}, @tt{x86_64-apple-macos}, @tt{i386-apple-macos}],
    [@elem{raw code}, @tt{aarch64}, @tt{x86_64}, @tt{i386}],
  )

  Some ELF objects have other triples:
  @itemlist(
    @item{For AArch64 with big-endian data, the triple
    starts with @tt{aarch64_be}.},

    @item{For the 32-bit ELF class, the triple ends with
    @tt{_ilp32} for AArch64 (as in
    @tt{aarch64-linux-gnu_ilp32}), and is
    @tt{x86_64-linux-gnux32} for x86-64.})

  LLVM assembles raw code into an ELF object.
}

@//=============================================================================
@section(~tag: "disasm-reassembly"){Reassembly}

The assembly is meant for LLVM's assembler with its default
options, as in the following command, with the printer's
@rhombus(AssemblyPrinter.triple):

@verbatim(~indent: 2){
llvm-mc -filetype=obj -triple=@italic{triple} @italic{file}
}

The result is the same as the original object, as far as the
parts of an object that assembly expresses go. Every section
with contents should come back byte for byte, with the same
relocations, by offset, type, symbol, and addend. This holds
whether instructions are printed with or without aliases,
and in either x86 syntax.

The assembly of raw code reassembles to the same bytes,
whatever address it is assembled at.

@//-----------------------------------------------------------------------------
@subsection(~tag: "disasm-not-preserved"){What Is Not Preserved}

Anything about an object that its sections, symbols, and
relocations do not determine is lost, such as its file
layout, and the order of its symbols and strings.

For AArch64, LLVM's assembler rejects a @tt{movprfx} before
an instruction that cannot have one, as when data is decoded
as code.

In ELF, these do not survive:
@itemlist(
  @item{a local symbol with the same name as an earlier one
  in the same object, which assembly cannot define;},

  @item{a local symbol whose name starts with @tt{.L}, which
  the assembler leaves out of the symbol table;},

  @item{a symbol beyond the end of its section;},

  @item{the entry size of a section without the
  @tt{SHF_MERGE} flag, such as GCC's @tt{.init_array}; and},

  @item{the section symbol of a relocation that needs a
  @tt{.reloc} directive (see
  @secref("disasm-assembly-reloc")), if its section is
  compressed or needs a @tt{unique} ID. The directive can
  then only name a label at the section's start instead.})

In Mach-O, these do not survive:
@itemlist(
  @item{the @tt{LC_DATA_IN_CODE} entries (@tt{.data_region}
  directives) and linker optimization hints (@tt{.loh}
  directives), neither of which affects code or
  relocations;},

  @item{a relocation without a symbolic form, which appears
  only as a comment, since LLVM's assembler has no
  @tt{.reloc} directive for Mach-O;},

  @item{an indirect symbol of a symbol-pointer or stub
  section that is absolute, or that is local without a local
  symbol at the address in its entry; and},

  @item{a local symbol whose name starts with @tt{L}, which
  the assembler leaves out of the symbol table, or is like
  @tt{ltmp0}, which is taken for one that the assembler
  makes itself.})

@//=============================================================================
@section(~tag: "disasm-assembly-contents"){Contents}

The assembly consists of the following.

@itemlist(
  @item{@bold{Sections.} Every section that is visited has a
  @tt{.section} directive, in the object's order, followed
  by a @tt{.p2align} for its alignment. The directive has,
  for ELF, the section's flags, type, entry size, section
  group, and linked-to section, and for Mach-O, its segment,
  type, and attributes.},

  @item{@bold{Symbols.} Every symbol that is defined in a
  section has a label in its place. Undefined, absolute, and
  common symbols come after the sections. Directives give a
  symbol's attributes (see
  @secref("disasm-assembly-symbols")).},

  @item{@bold{Instructions} are printed exactly, so that
  they assemble to the same bytes. They have expressions in
  place of relocated fields, and labels in place of other
  PC-relative targets (see
  @secref("disasm-assembly-targets")).},

  @item{@bold{Data} is a sequence of @tt{.byte} directives.
  Where a relocation applies, there is instead a directive
  such as @tt{.xword}, @tt{.quad}, or @tt{.long}, with an
  expression that reproduces the relocation, such as
  @tt{.long .text-.+0x1c} or @tt{.quad _ext_fn}.},

  @item{@bold{Properties of an ELF object.} There are
  directives for its source file name (@tt{.file}) and, in
  place of its section, its address-significance table
  (@tt{.addrsig} and @tt{.addrsig_sym}).},

  @item{@bold{Properties of a Mach-O object.} There are
  directives for the platforms that it is for, with the
  versions of the operating system and SDK, and for its
  @tt{MH_SUBSECTIONS_VIA_SYMBOLS} flag. A platform that
  LLVM's assembler does not accept is left out.},

  @item{@bold{Indirect symbols.} In Mach-O, each entry of a
  section of symbol pointers (such as
  @tt{__IMPORT,__pointers}) or of stubs comes after an
  @tt{.indirect_symbol} directive.})

An ELF section needs a @tt{unique} ID in its directive in
either of two cases:
@itemlist(
  @item{An earlier section has the same name, section group,
  and linked-to section.},

  @item{It shares the name of a section that LLVM's
  assembler defines itself, such as @tt{.data}, but not its
  type or flags.})

An x86 instruction with a difference of symbols in an
operand is in AT&T syntax even if the @rhombus(~syntax) of
the printer is @rhombus(#'intel), between directives that
change the syntax, since LLVM's assembler rejects it in
Intel syntax.

@//-----------------------------------------------------------------------------
@subsection(~tag: "disasm-assembly-symbols"){Symbols and Names}

The directives for a symbol's attributes include:

@table(
  [@elem{Format}, @elem{Directives}],
  [@elem{ELF}, @elem{@tt{.globl}, @tt{.weak}, @tt{.hidden} (and those for the other visibilities), @tt{.type}, @tt{.size}, and @tt{.variant_pcs}}],
  [@elem{Mach-O}, @elem{@tt{.globl}, @tt{.private_extern}, @tt{.weak_definition}, @tt{.weak_reference}, @tt{.no_dead_strip}, @tt{.alt_entry}, @tt{.cold}, and @tt{.desc} for bits of the description that have no directive of their own}],
)

Names are never demangled, since assembly must name the
symbols that the object actually defines and refers to. A
name is quoted if it is not a valid identifier in assembly,
or if the assembler would take it for something else:
@itemlist(
  @item{for AArch64, a register, or a shift or extension,
  such as @tt{lsl}; or},

  @item{for x86 in Intel syntax, a register, or a keyword,
  such as @tt{offset}, @tt{byte}, or @tt{and}.})

@//-----------------------------------------------------------------------------
@subsection(~tag: "disasm-assembly-targets"){PC-Relative Targets}

An instruction's PC-relative target, if no relocation
applies to it, is usually a label in the same section:
@itemlist(
  @item{a symbol at the target, if there is one that LLVM's
  assembler does not make a relocation for, such as a local
  ELF symbol or a symbol of raw code; or otherwise},

  @item{a synthesized label, such as @tt{.Ldis1_118} at
  offset @tt{0x118} of the section with index @rhombus(1),
  or @tt{Ldis1_118} for Mach-O.})

Some targets are written differently:
@itemlist(
  @item{@bold{In raw code}, a target where no label can be,
  such as one outside the code, is an offset from the
  nearest symbol before it, as in @tt{b log+0x10}. A symbol
  outside the code is set to its address relative to the
  code, by a directive such as @tt{.set log, . + 0xefe4}
  after the code. The assembler can then resolve every
  target.},

  @item{@bold{In an object}, a target where no label can be,
  such as in the middle of another instruction, is an offset
  from the instruction's own label. So is a target in an
  x86-64 Mach-O object with a symbol between it and the
  instruction, since LLVM's assembler would make a
  relocation for another label.},

  @item{@bold{A RIP-relative operand} of x86 keeps its
  displacement as a number.},

  @item{@bold{An @tt{adrp}} without a relocation is written
  as its word, with @tt{.inst}, since the assembler would
  need a relocation for any label.})

@//-----------------------------------------------------------------------------
@subsection(~tag: "disasm-assembly-reloc"){Relocations as Directives}

In an ELF object, a relocation that no expression would
reproduce becomes a @tt{.reloc} directive, and the field
that it applies to has the value in place. This happens
where:
@itemlist(
  @item{The relocation's type has no symbolic form in LLVM's
  syntax. For example, @tt{R_AARCH64_TLSDESC_CALL} merely
  marks a call.},

  @item{LLVM's assembler would do something else with the
  expression. For example, it would choose
  @tt{R_X86_64_PLT32} instead of @tt{R_X86_64_PC32} for a
  call, make a @tt{movz} for a signed thread-local offset a
  @tt{movn}, or resolve a reference to a local symbol in the
  same section.},

  @item{The instruction can be printed exactly only as
  bytes. For example, the @tt{addl $_GLOBAL_OFFSET_TABLE_+k,
  %eax} of 32-bit position-independent code has the longer
  of the two encodings of an @tt{addl} to @tt{%eax}. It
  loses its symbolic operand, even though LLVM's assembler
  would reproduce it from another spelling.},

  @item{The relocation is one of an
  @tt{.llvm.call-graph-profile} section, for which the
  assembly has no @tt{.cg_profile} directives.},

  @item{The relocation is against a named local symbol,
  except in the cases below.})

LLVM's assembler makes most relocations against a local
symbol against the symbol's section instead, with the
symbol's offset added to the addend. An expression that
names the symbol therefore reproduces the relocation only in
the cases where the assembler keeps the symbol, which are:
@itemlist(
  @item{The symbol is an indirect function
  (@tt{STT_GNU_IFUNC}).},

  @item{The symbol is in a TLS section.},

  @item{The symbol is in a mergeable section
  (@tt{SHF_MERGE}), and the addend is not zero or the type
  is @tt{R_386_GOTOFF}.},

  @item{The expression's specifier is one whose relocations
  need a symbol. For x86, these are @tt{GOT}, @tt{PLT}, and
  @tt{GOTPCREL}. For AArch64, they are those of the GOT and
  of TLS offsets, such as @tt{:got_lo12:} and
  @tt{:tprel_lo12:}.})

Clang's objects have no other relocations against local
symbols, since LLVM made them. Objects from GNU's assembler
do, since it keeps local symbols in many more relocations,
such as those of calls to static functions in other
sections.

LLVM's assembler has an option to keep local symbols
(@tt{llvm-mc -reloc-section-sym=internal}), but the assembly
does not rely on it.

@//-----------------------------------------------------------------------------
@subsection(~tag: "disasm-assembly-i386-macho"){Relocations of 32-Bit x86 Mach-O Objects}

In a Mach-O object for 32-bit x86, a relocation can refer to
an address, rather than to a symbol or section:
@itemlist(
  @item{A scattered @tt{GENERIC_RELOC_VANILLA} refers to an
  address plus an offset.},

  @item{A @tt{GENERIC_RELOC_SECTDIFF} or
  @tt{GENERIC_RELOC_LOCAL_SECTDIFF}, with the
  @tt{GENERIC_RELOC_PAIR} after it, refers to the difference
  of two addresses, as in the references of
  position-independent code to its PIC base.})

LLVM's assembler chooses among these forms by the symbols in
the expression. The assembly therefore names each address
with a symbol that leads to the same form, if there is one:
a symbol that is defined there, is not a weak definition,
and is external for @tt{GENERIC_RELOC_SECTDIFF}, but not for
@tt{GENERIC_RELOC_LOCAL_SECTDIFF}. Otherwise, it uses a
label, as in @tt{movl _counter-Ldis0_b(%ecx), %eax}.
