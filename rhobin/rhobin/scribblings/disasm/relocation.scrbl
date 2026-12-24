#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/relocation open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhobin/x86/field open
      rhombus open)

@title(~tag: "disasm-relocations"){Relocations and Expressions}

@docmodule(~open, rhobin/disasm/relocation)

These classes are for the arguments of the methods of a
@rhombus(SectionVisitor, ~class). Names are byte strings as
the object has them, without demangling or quoting, which
the printers apply.

@doc(
  class Location(section, offset :: Int)
){
  A position at @rhombus(offset) in a section, which is
  whatever a @rhombus(ListingVisitor, ~class) returned for
  the section. The position may lie outside the section
  (before its start, if @rhombus(offset) is negative, or
  after its end), as the target of a branch out of raw code
  does.
}

@doc(
  class Relocation(
    ~offset: offset :: Nat,
    ~size: size :: Nat,
    ~type: type :: Int,
    ~type_name: type_name :: String,
    ~symbol: symbol :: maybe(ImmutableBytes) = #false,
    ~location: location :: maybe(Location) = #false,
    ~addend: addend :: Int = 0,
    ~pc_relative: pc_relative :: Boolean = #false,
    ~minus: minus :: maybe(ImmutableBytes) = #false,
    ~address: address :: maybe(Nat) = #false,
    ~minus_address: minus_address :: maybe(Nat) = #false
  )
){
  A relocation of an ELF or Mach-O object, in a form common
  to both, which applies to the @rhombus(size) bytes at
  @rhombus(offset) in its section (rather than in the
  instruction or data that it is visited with).

  The @rhombus(type) is the relocation's type, as the format
  numbers it, and the @rhombus(type_name) is its name, as
  LLVM spells it: e.g., @rhombus("R_AARCH64_CALL26"),
  @rhombus("R_X86_64_PLT32"), or @rhombus("R_386_GOTPC")
  for ELF, and @rhombus("ARM64_RELOC_PAGE21") or
  @rhombus("X86_64_RELOC_BRANCH") for Mach-O (or the number
  itself, for an unknown type).

  The @rhombus(symbol) is the name of the relocation's
  target symbol, or, for a section-relative relocation
  (i.e., one against an ELF section symbol, or a Mach-O
  relocation that is not external), the name of the target
  section, the start of which is then the
  @rhombus(location). For a Mach-O scattered relocation (of
  32-bit x86), which refers to an address instead, the
  @rhombus(address) is that address (the relocation's
  @tt{r_value}), the @rhombus(location) is where it is, and
  the @rhombus(symbol) is the name of the section there. The
  @rhombus(symbol) is @rhombus(#false) for a relocation
  without a symbol, and the @rhombus(location) and
  @rhombus(address) are @rhombus(#false) for one that does
  not refer to a section or an address.

  The @rhombus(addend) is whatever the format records as the
  addend: the addend of an ELF relocation with an explicit
  one, and the value in place for one without (as for
  32-bit x86); the addend of a Mach-O arm64 relocation, from
  its @tt{ARM64_RELOC_ADDEND}, if any; and otherwise, for
  Mach-O, the value in place.

  The @rhombus(pc_relative) field tells whether the
  relocation is PC-relative, i.e., whether the value that it
  computes depends on the place that it relocates (or on
  that place's page): for Mach-O, it is the relocation's
  @tt{r_pcrel}, and for ELF, whose relocation types imply
  whether they are PC-relative, it follows from the type (so
  that it is @rhombus(#true) for @tt{R_X86_64_PC32},
  @tt{R_X86_64_PLT32}, @tt{R_X86_64_GOTPCRELX},
  @tt{R_386_GOTPC}, @tt{R_AARCH64_CALL26},
  @tt{R_AARCH64_ADR_PREL_PG_HI21}, @tt{R_AARCH64_PREL32},
  and the like, and @rhombus(#false) for
  @tt{R_X86_64_64}, @tt{R_386_GOTOFF},
  @tt{R_AARCH64_ADD_ABS_LO12_NC}, and the like). The
  @rhombus(minus) is the subtracted
  symbol of a Mach-O @tt{SUBTRACTOR} pair, which becomes a
  single relocation, with the type of the pair's second
  relocation; similarly, an @tt{ARM64_RELOC_ADDEND} becomes
  part of the relocation that follows it. In the same way, a
  32-bit x86 @tt{GENERIC_RELOC_SECTDIFF} or
  @tt{GENERIC_RELOC_LOCAL_SECTDIFF} and the
  @tt{GENERIC_RELOC_PAIR} after it become a single
  relocation, whose @rhombus(minus_address) is the address
  of the pair (i.e., the address that is subtracted).
}

@doc(
  class Ref(
    ~field: field :: maybe(Nat) = #false,
    ~expr: expr :: Expr,
    ~relocation: relocation :: Relocation
  )
){
  The replacement of a field of an instruction or of data by
  an expression, @rhombus(expr), which expresses the
  @rhombus(relocation).

  The @rhombus(field) is the offset of the field from the
  start of the instruction (as in @rhombus(Field, ~class))
  or data, which is also that of the relocation. It is
  @rhombus(#false) for an AArch64 instruction, which has at
  most one @tech{relocatable value}.

  The @rhombus(expr) is what makes LLVM's assembler produce
  the same relocation, which is not always the relocation's
  symbol and addend; for an x86 PC-relative field, for
  instance, the addend is relative to the end of the
  instruction rather than to the field, so a
  @tt{R_X86_64_PC32} with the addend @rhombus(-4) in the
  last four bytes of an instruction has an @rhombus(expr)
  with the addend @rhombus(0).
}

@doc(
  class Expr(
    ~symbol: symbol :: ImmutableBytes || Location,
    ~addend: addend :: Int = 0,
    ~specifier: specifier :: maybe(String) = #false,
    ~minus: minus :: maybe(
      ImmutableBytes || Location || Any.of(#'here)) = #false
  )
){
  A symbolic expression: the value of @rhombus(symbol) plus
  @rhombus(addend), less the value of @rhombus(minus) (if
  any), with a relocation @rhombus(specifier) (if any) that
  selects a relocation type, such as @rhombus("lo12"),
  @rhombus("got_lo12"), or @rhombus("tprel_hi12") for ELF
  AArch64, @rhombus("PAGEOFF") or @rhombus("GOTPAGE") for
  Mach-O arm64, and @rhombus("PLT"), @rhombus("GOTPCREL"),
  or @rhombus("TPOFF") for x86.

  The @rhombus(symbol) and @rhombus(minus) are each a name
  or a location (i.e., a place without a name of its own),
  and the @rhombus(minus) can also be @rhombus(#'here),
  which stands for the expression's own position, as in a
  PC-relative data relocation. The printers spell an
  expression as LLVM does for the object's format and
  architecture: as @tt{:lo12:foo+0x8} for ELF AArch64, as
  @tt{_foo+0x8@"@"PAGEOFF} for Mach-O arm64, and as
  @tt{foo@"@"GOTPCREL+0x8} for x86, with @tt{.} for
  @rhombus(#'here). A location is spelled with a label (or,
  for ELF, as the section's name plus an offset), as
  described in @secref("disasm-text") and
  @secref("disasm-assembly").
}
