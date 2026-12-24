#lang rhombus/scribble/manual

@(import:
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
  flushes @rhombus(out). Since what the assembly of a line
  looks like can depend on any other part of the object, the
  printer keeps everything until then.

  Instructions are printed as their preferred aliases if
  @rhombus(aliases) is true, and x86 instructions are in the
  given @rhombus(syntax) (which is ignored for AArch64). For
  x86 in Intel syntax, the assembly begins with
  @tt{.intel_syntax noprefix}.

  See the start of @secref("disasm") for an example.
}

@doc(
  property (ap :: AssemblyPrinter).triple :: String
){
  An LLVM target triple for assembling the assembly (as by
  @tt{llvm-mc -filetype=obj -triple=@italic{triple}}), once
  @rhombus(ap) has visited the target:
  @rhombus("aarch64-linux-gnu"),
  @rhombus("x86_64-linux-gnu"), or
  @rhombus("i386-linux-gnu") for an ELF object (or
  @rhombus("aarch64_be-linux-gnu") for big-endian data, and
  @rhombus("aarch64-linux-gnu_ilp32"),
  @rhombus("aarch64_be-linux-gnu_ilp32"), or
  @rhombus("x86_64-linux-gnux32") for the 32-bit class);
  @rhombus("arm64-apple-macos"),
  @rhombus("x86_64-apple-macos"), or
  @rhombus("i386-apple-macos") for a Mach-O object; and
  @rhombus("aarch64"), @rhombus("x86_64"), or
  @rhombus("i386") for raw code, which LLVM assembles into
  an ELF object.
}

@//=============================================================================
@section(~tag: "disasm-reassembly"){Reassembly}

The assembly is meant to be assembled by LLVM's assembler
(as @tt{llvm-mc -filetype=obj}, for the printer's
@rhombus(AssemblyPrinter.triple)) into an object that is the
same as the original, as far as the parts of an object that
assembly expresses go: its sections with contents should
come back byte for byte, with the same relocations (by
offset, type, symbol, and addend), whether instructions are
printed with or without aliases, and in either x86 syntax.
More specifically, the assembly reproduces:
@itemlist(
  @item{every section with contents, in the object's order,
  with a @tt{.section} directive for its flags, type, entry
  size, section group, and linked-to section (for ELF, with
  a @tt{unique} ID where several sections share a name, or
  where a section shares the name of one that LLVM's
  assembler defines itself, such as @tt{.data}, but not its
  type or flags), or for its segment, type, and attributes
  (for Mach-O), followed by a @tt{.p2align} for its
  alignment;},

  @item{every symbol, defined with a label in its place (or,
  for an undefined, absolute, or common symbol, after the
  sections) and with directives for its attributes:
  @tt{.globl}, @tt{.weak}, @tt{.hidden} (and the other
  visibilities), @tt{.type}, @tt{.size}, and
  @tt{.variant_pcs} for ELF, and @tt{.globl},
  @tt{.private_extern}, @tt{.weak_definition},
  @tt{.weak_reference}, @tt{.no_dead_strip},
  @tt{.alt_entry}, @tt{.cold}, and so on for Mach-O (with
  @tt{.desc} for any other bits of its description);},

  @item{every instruction, printed exactly, so that it
  assembles to the same bytes, with expressions in place of
  relocated fields, and with labels in place of PC-relative
  targets (a local ELF symbol or a symbol of raw code at the
  target if there is one, and otherwise a synthesized label,
  such as @tt{.Ldis1_118} at offset @tt{0x118} of section
  @rhombus(1), or @tt{Ldis1_118} for Mach-O; or, for a
  target outside raw code, an offset from the nearest symbol
  before it, as described in @secref("disasm-raw"); or, in
  an x86-64 Mach-O object, for a target with a symbol
  between it and the instruction, for which LLVM's assembler
  would make a relocation, an offset from the instruction's
  own label);},

  @item{data as @tt{.byte} directives, except where a
  relocation applies, which becomes a directive such as
  @tt{.xword}, @tt{.quad}, or @tt{.long} with an expression
  that reproduces the relocation (such as
  @tt{.long .text-.+0x1c} or @tt{.quad _ext_fn}); and},

  @item{the object's @tt{.llvm_addrsig} section (as
  @tt{.addrsig_sym} directives), its source file name (as
  @tt{.file}), and, for Mach-O, its build version (with the
  SDK's, if the platform is one that LLVM's assembler
  accepts) and its @tt{MH_SUBSECTIONS_VIA_SYMBOLS} flag.})

A relocation that has no symbolic form in LLVM's syntax,
because its type has none (such as
@tt{R_AARCH64_TLSDESC_CALL}, which merely marks a call),
because LLVM's assembler would do something else with the
expression there (such as choosing @tt{R_X86_64_PLT32}
instead of @tt{R_X86_64_PC32} for a call, making a @tt{movz}
for a signed thread-local offset a @tt{movn}, or resolving a
reference to a local symbol in the same section), or because
its instruction can be printed exactly only as bytes, is
reproduced with a @tt{.reloc} directive in an ELF object;
similarly, the relocations of an
@tt{.llvm.call-graph-profile} section are reproduced with
@tt{.reloc} directives, rather than as @tt{.cg_profile}
directives.

A relocation against a named local symbol (rather than
against a section symbol) also needs care, since LLVM's
assembler makes most relocations against a local symbol
against the symbol's section instead, with the symbol's
offset added to the addend; so an expression that names
the symbol would not reproduce the relocation. LLVM's
assembler keeps the symbol only in particular cases, which
the assembly therefore mirrors: when the symbol is an
indirect function (@tt{STT_GNU_IFUNC}), when it is in a TLS
section, when it is in a mergeable section
(@tt{SHF_MERGE}) and the addend is not zero (or the type is
@tt{R_386_GOTOFF}, whatever the addend), and when the
expression's specifier is one whose relocations need a
symbol: @tt{GOT}, @tt{PLT}, or @tt{GOTPCREL} for x86, and
those of the GOT and of TLS offsets (such as
@tt{:got_lo12:} and @tt{:tprel_lo12:}) for AArch64. In
those cases, the relocated field has its expression as
usual; in all others, the relocation is reproduced with a
@tt{.reloc} directive, and the field with the value in
place. Clang's objects have only the former kind of
relocation against local symbols (such as the
@tt{R_386_GOTOFF} references to constants in 32-bit
position-independent code), since LLVM made them; objects
from GNU's assembler, which keeps local symbols in many
more relocations (such as those of calls to static
functions in other sections), have both kinds.

@margin_note{LLVM's assembler can be told to keep local
symbols in relocations, with @tt{llvm-mc
-reloc-section-sym=internal}, but the assembly does not
assume that option, and is meant for the assembler's
defaults.}

Names are never demangled in assembly, since assembly must
name the symbols that the object actually defines and refers
to; a name that is not a valid identifier in assembly is
quoted instead, as is one that the assembler would take for
something else: for AArch64, that of a register, or of a
shift or extension (such as @tt{lsl}); and for x86 in Intel
syntax, that of a register, or a keyword (such as
@tt{offset}, @tt{byte}, or @tt{and}). For x86 in Intel
syntax, the assembly begins with
@tt{.intel_syntax noprefix}.

The following are known not to round-trip:
@itemlist(
  @item{Anything about an object that its sections, symbols,
  and relocations do not determine, such as the order of
  its symbols and strings, and its file layout.},

  @item{In ELF, a second local symbol with the same name as
  another in the same object, which assembly cannot define;
  a local symbol whose name starts with @tt{.L}, which the
  assembler leaves out of the symbol table; a symbol beyond
  the end of its section; the entry size of a section
  without the @tt{SHF_MERGE} flag (such as GCC's
  @tt{.init_array}); and the section symbol of a relocation
  that needs a @tt{.reloc} directive, if its section needs a
  @tt{unique} ID or is compressed, since the directive can
  only name a label at the section's start instead.},

  @item{An AArch64 @tt{movprfx} before an instruction that
  cannot have one (as when data is decoded as code), which
  LLVM's assembler rejects.},

  @item{In Mach-O, the @tt{LC_DATA_IN_CODE} entries (i.e.,
  @tt{.data_region} directives) and linker optimization
  hints (@tt{.loh} directives), neither of which affects
  code or relocations; any relocation without a symbolic
  form, which is reproduced only as a comment, since LLVM's
  assembler has no @tt{.reloc} directive for Mach-O; and an
  indirect symbol of a symbol-pointer or stub section that
  is absolute, or that is local without a local symbol at
  the address in its entry; and a local symbol whose name
  starts with @tt{L}, which the assembler leaves out of the
  symbol table, or is like @tt{ltmp0}, which is taken for
  one that the assembler makes itself.})

For 32-bit x86, a Mach-O object's relocations refer to
addresses as well as to symbols and sections: a scattered
@tt{GENERIC_RELOC_VANILLA} refers to an address plus an
offset, and a @tt{GENERIC_RELOC_SECTDIFF} or
@tt{GENERIC_RELOC_LOCAL_SECTDIFF} (with the
@tt{GENERIC_RELOC_PAIR} that follows it) to the difference
of two addresses, as in the references of
position-independent code to its PIC base. LLVM's
assembler chooses among these forms by the expression's
symbols, so the assembly names each address with a symbol
that leads it to the same form, where there is one (a
symbol defined there that is not a weak definition, and
that is external for @tt{GENERIC_RELOC_SECTDIFF} and not
external for @tt{GENERIC_RELOC_LOCAL_SECTDIFF}), and
otherwise with a label, as in @tt{movl
_counter-Ldis0_b(%ecx), %eax}. The entries of a section of
symbol pointers (such as @tt{__IMPORT,__pointers}) or of
stubs, for any architecture, are each preceded by their
@tt{.indirect_symbol} directive.

@margin_note{An x86 instruction that can be printed exactly
only as bytes loses its symbolic operand, even though LLVM's
assembler would reproduce it from another spelling; this
happens with 32-bit position-independent code, for instance,
whose @tt{addl $_GLOBAL_OFFSET_TABLE_+k, %eax} has the
longer of the two encodings of an @tt{addl} to
@tt{%eax}. The bytes and the @tt{.reloc} directive still
reproduce the instruction and its relocation, however.}
