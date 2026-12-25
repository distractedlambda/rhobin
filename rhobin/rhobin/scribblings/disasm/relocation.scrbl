#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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
@rhombus(SectionVisitor, ~class). Names are byte strings,
exactly as the object has them.

@doc(
  class Location(section, offset :: Int)
){
  A position at the @rhombus(offset) in a section, which is
  whatever a @rhombus(ListingVisitor, ~class) returned for
  the section.

  The position may lie outside the section: before its
  start, if the @rhombus(offset) is negative, or after its
  end. The target of a branch out of raw code is an example.
}

@//=============================================================================
@section(~tag: "disasm-relocation-class"){Relocations}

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
  to both.

  @bold{Place.} The relocation applies to the @rhombus(size)
  bytes at the @rhombus(offset) in its section (rather than
  in the instruction or data that it is visited with).

  @bold{Type.} The @rhombus(type) is the relocation's type,
  as the format numbers it. The @rhombus(type_name) is its
  name, as LLVM spells it, such as
  @rhombus("R_AARCH64_CALL26") for ELF or
  @rhombus("ARM64_RELOC_PAGE21") for Mach-O. For an unknown
  type, it is the number itself.

  @bold{Target.} What the relocation refers to determines
  three fields:

  @table(
    [@elem{Refers to}, @rhombus(symbol), @rhombus(location), @rhombus(address)],
    [@elem{a symbol}, @elem{its name}, @rhombus(#false), @rhombus(#false)],
    [@elem{a section}, @elem{the section's name}, @elem{the section's start}, @rhombus(#false)],
    [@elem{an address}, @elem{the name of the section there}, @elem{where the address is}, @elem{the address}],
    [@elem{nothing}, @rhombus(#false), @rhombus(#false), @rhombus(#false)],
  )

  A relocation refers to a section if it is against an ELF
  section symbol, or if it is a Mach-O relocation that is
  not external. The @rhombus(location) is @rhombus(#false)
  if the section is not visited. Only a scattered
  relocation, of 32-bit x86 Mach-O, refers to an address
  (its @tt{r_value}). Its @rhombus(symbol) and
  @rhombus(location) are @rhombus(#false) if no section is
  there.

  @bold{Addend.} The @rhombus(addend) is whatever the format
  records as the addend:
  @itemlist(
    @item{for ELF, the relocation's explicit addend, or the
    value in place for a relocation without one (as for
    32-bit x86);},

    @item{for the field of an instruction in a Mach-O arm64
    object, that of the @tt{ARM64_RELOC_ADDEND} before the
    relocation, or @rhombus(0) without one; and},

    @item{for other Mach-O relocations, the value in
    place.})

  @bold{PC-relative relocations.} The @rhombus(pc_relative)
  field tells whether the value that the relocation computes
  depends on the place that it relocates, or on that place's
  page. For Mach-O, it is the relocation's @tt{r_pcrel}. For
  ELF, it follows from the type:

  @table(
    [@elem{Value}, @elem{Examples}],
    [@rhombus(#true), @elem{@tt{R_X86_64_PC32}, @tt{R_X86_64_PLT32}, @tt{R_X86_64_GOTPCRELX}, @tt{R_386_GOTPC}, @tt{R_AARCH64_CALL26}, @tt{R_AARCH64_ADR_PREL_PG_HI21}, @tt{R_AARCH64_PREL32}}],
    [@rhombus(#false), @elem{@tt{R_X86_64_64}, @tt{R_386_GOTOFF}, @tt{R_AARCH64_ADD_ABS_LO12_NC}}],
  )

  @bold{Pairs.} Some Mach-O relocations come in pairs, each
  of which becomes a single @rhombus(Relocation, ~class):
  @itemlist(
    @item{An @tt{ARM64_RELOC_ADDEND} becomes the
    @rhombus(addend) of the relocation after it.},

    @item{A @tt{SUBTRACTOR} becomes the @rhombus(minus) of
    the relocation after it, which is the name of the
    subtracted symbol.},

    @item{For 32-bit x86, a @tt{GENERIC_RELOC_PAIR} becomes
    the @rhombus(minus_address) of the
    @tt{GENERIC_RELOC_SECTDIFF} or
    @tt{GENERIC_RELOC_LOCAL_SECTDIFF} before it, which is
    the subtracted address.})
}

@//=============================================================================
@section(~tag: "disasm-expressions"){Symbolic Expressions}

@doc(
  class Expr(
    ~symbol: symbol :: ImmutableBytes || Location,
    ~addend: addend :: Int = 0,
    ~specifier: specifier :: maybe(String) = #false,
    ~minus: minus :: maybe(
      ImmutableBytes || Location || Any.of(#'here)) = #false
  )
){
  A symbolic expression: the value of the @rhombus(symbol)
  plus the @rhombus(addend), less the value of
  @rhombus(minus), if any.

  The @rhombus(symbol) and @rhombus(minus) are each a name,
  or a location for a place without a name of its own. The
  @rhombus(minus) can also be @rhombus(#'here), which stands
  for the expression's own position, as in a PC-relative
  data relocation.

  The relocation @rhombus(specifier), if any, selects a
  relocation type. The specifiers depend on the format and
  architecture, and so does the way in which the printers
  spell an expression:

  @table(
    [@elem{Object}, @elem{Specifiers}, @elem{Spelling}],
    [@elem{ELF, AArch64}, @elem{@rhombus("lo12"), @rhombus("got_lo12"), @rhombus("tprel_hi12"), ...}, @tt{:lo12:foo+0x8}],
    [@elem{Mach-O, arm64}, @elem{@rhombus("PAGEOFF"), @rhombus("GOTPAGE"), ...}, @tt{_foo+0x8@"@"PAGEOFF}],
    [@elem{either, x86}, @elem{@rhombus("PLT"), @rhombus("GOTPCREL"), @rhombus("TPOFF"), ...}, @tt{foo@"@"GOTPCREL+0x8}],
  )

  The printers spell @rhombus(#'here) as @tt{.}, and a
  location as a label or, for ELF, as the section's name
  plus an offset (see @secref("disasm-text-locations")).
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
  or data, which is also where the relocation applies. It is
  @rhombus(#false) for an AArch64 instruction, which has at
  most one @tech{relocatable value}.

  The @rhombus(expr) is what makes LLVM's assembler produce
  the same relocation, which is not always the relocation's
  symbol and addend. For an x86 PC-relative field, for
  instance, the addend of the relocation is relative to the
  field, but that of the expression is relative to the end
  of the instruction. An @tt{R_X86_64_PC32} with the addend
  @rhombus(-4) in the last four bytes of an instruction
  therefore has an @rhombus(expr) with the addend
  @rhombus(0).
}
