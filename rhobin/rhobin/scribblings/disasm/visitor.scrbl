#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/aarch64/visitor.Quirk
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/relocation open
      rhobin/disasm/target open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhobin/elf/header open
      rhobin/elf/section open
      rhobin/elf/symbol open
      rhobin/elf/visitor.ObjectVisitor
      rhobin/macho/command open
      rhobin/x86/encoding.Encoding
      rhombus open)

@title(~tag: "disasm-visitor"){Listing Visitors}

@docmodule(~open, rhobin/disasm/visitor)

@doc(
  class ListingVisitor():
    nonfinal
){
  A @tech(~key: "disassembly visitor"){visitor} for an
  object or raw code. @secref("disasm-visitors") describes
  what its methods have in common.
}

@doc(
  method (lv :: ListingVisitor).finish()
){
  Visits the end, after everything else.
  @rhombus(disassemble) and @rhombus(disassemble_raw) return
  whatever this method does.
}

@//=============================================================================
@section(~tag: "disasm-visiting-targets"){Targets}

@doc(
  method (lv :: ListingVisitor).set_target(
    format :: Format,
    arch :: Arch
  )
){
  Visits what is disassembled, before everything else: its
  format, and the architecture of its code.
}

@doc(
  method (lv :: ListingVisitor).set_elf_target(
    arch :: Arch,
    ~cls: cls :: Any.of(#'elf32, #'elf64) = #'elf64,
    ~byte_order: byte_order :: Any.of(#'little, #'big) = #'little
  )
){
  Visits the target of an ELF object. By default, calls
  @rhombus(ListingVisitor.set_target) with @rhombus(#'elf).

  The @rhombus(cls) and @rhombus(byte_order) are those of
  the object's header (see @secref("elf-visitor")).
}

@doc(
  method (lv :: ListingVisitor).set_macho_target(
    arch :: Arch,
    ~cls: cls :: Any.of(#'macho32, #'macho64) = #'macho64,
    ~byte_order: byte_order :: Any.of(#'little, #'big) = #'little,
    ~flags: flags :: Set = Set{}
  )
){
  Visits the target of a Mach-O object. By default, calls
  @rhombus(ListingVisitor.set_target) with
  @rhombus(#'macho).

  The @rhombus(cls), @rhombus(byte_order), and
  @rhombus(flags) are those of the object's header (see
  @secref("macho-object")).
}

@doc(
  method (lv :: ListingVisitor).macho_build_version(
    platform :: Platform,
    min_os :: Version,
    ~sdk: sdk :: Version = Version(0),
    ~tools: tools :: List.of(BuildTool) = []
  )
){
  Visits a platform that a Mach-O object is for
  (@tt{LC_BUILD_VERSION}), with the versions of the
  operating system, the SDK, and the tools, as in
  @secref("macho-object").
}

@doc(
  method (lv :: ListingVisitor).macho_version_min(
    platform :: VersionMinPlatform,
    min_os :: Version,
    ~sdk: sdk :: Version = Version(0)
  )
){
  Visits a platform that a Mach-O object is for, in the
  older form that has a load command for each platform (such
  as @tt{LC_VERSION_MIN_MACOSX}), as in
  @secref("macho-object").
}

@//=============================================================================
@section(~tag: "disasm-visiting-sections"){Sections}

@doc(
  method (lv :: ListingVisitor).section(
    name :: ImmutableBytes,
    ~index: index :: Nat = 0,
    ~address: address :: Nat = 0,
    ~size: size :: Nat = 0,
    ~code: code :: Boolean = #false
  )
){
  Visits a section. The result stands for the section.

  @itemlist(
    @item{The @rhombus(name) is as tools print it. For
    Mach-O, it is the segment's name and the section's name
    with a comma between them, as in @tt{__TEXT,__text}.},

    @item{The @rhombus(index) is that of the section in the
    object, counting from @rhombus(0). For ELF, it counts
    all sections but the ``null'' one, including those that
    are not visited, so it is one less than ELF's own
    section index.},

    @item{The @rhombus(address) and @rhombus(size) are the
    section's address and its size in memory.},

    @item{The @rhombus(code) argument says whether it is a
    @tech{code section}.})
}

@doc(
  method (lv :: ListingVisitor).elf_section(
    name :: ImmutableBytes,
    ~index: index :: Nat = 0,
    ~type: type = #'progbits,
    ~flags: flags :: Set = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1,
    ~size: size :: Nat = 0,
    ~entry_size: entry_size :: Nat = 0,
    ~code: code :: Boolean = #false
  )
){
  Visits a section of an ELF object. By default, calls
  @rhombus(ListingVisitor.section).

  The additional arguments are as for
  @rhombus(ObjectVisitor.section), except that the
  @rhombus(type) is @rhombus(#'nobits) for a section without
  contents.
}

@doc(
  method (lv :: ListingVisitor).set_elf_link(section, link)
){
  Visits the link from one ELF section to another
  (@tt{sh_link}), if both are visited.
}

@doc(
  method (lv :: ListingVisitor).macho_section(
    segment_name :: ImmutableBytes,
    name :: ImmutableBytes,
    ~index: index :: Nat = 0,
    ~type: type = #'regular,
    ~attributes: attributes :: Set = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1,
    ~size: size :: Nat = 0,
    ~reserved2: reserved2 :: Nat = 0,
    ~code: code :: Boolean = #false
  )
){
  Visits a section of a Mach-O object. By default, calls
  @rhombus(ListingVisitor.section) with its full name, such
  as @tt{__TEXT,__text}.

  The additional arguments are as in
  @secref("macho-object").
}

@//=============================================================================
@section(~tag: "disasm-visiting-symbols"){Symbols}

@doc(
  method (lv :: ListingVisitor).symbol(
    name :: ImmutableBytes,
    ~location: location :: maybe(Location) = #false,
    ~address: address :: maybe(Nat) = #false
  )
){
  Visits a symbol. The result stands for the symbol.

  @itemlist(
    @item{The @rhombus(location) is where the symbol's label
    is, or @rhombus(#false) for a symbol without one (see
    @secref("disasm-lines")).},

    @item{The @rhombus(address) is the symbol's address, or
    @rhombus(#false) for a symbol that is not defined in the
    object, or that has yet to be allocated.})
}

@doc(
  method (lv :: ListingVisitor).elf_symbol(
    name :: ImmutableBytes,
    ~location: location :: maybe(Location) = #false,
    ~address: address :: maybe(Nat) = #false,
    ~section: section = #'undefined,
    ~value: value :: Nat = 0,
    ~size: size :: Nat = 0,
    ~type: type :: SymbolType = #'notype,
    ~binding: binding :: SymbolBinding = #'local,
    ~visibility: visibility :: SymbolVisibility = #'default,
    ~other: other :: Byte = 0
  )
){
  Visits a symbol of an ELF object. By default, calls
  @rhombus(ListingVisitor.symbol).

  The @rhombus(section) that defines the symbol is what this
  visitor returned for it, or @rhombus(#false) if the
  section is not visited (such as a string table).
  Otherwise, it and the additional arguments are as in
  @secref("elf-visitor").
}

@doc(
  method (lv :: ListingVisitor).macho_symbol(
    name :: ImmutableBytes,
    ~location: location :: maybe(Location) = #false,
    ~address: address :: maybe(Nat) = #false,
    ~section: section = #'undefined,
    ~value: value :: Nat = 0,
    ~external: external :: Boolean = #false,
    ~private_external: private_external :: Boolean = #false,
    ~description: description :: Nat = 0
  )
){
  Visits a symbol of a Mach-O object. By default, calls
  @rhombus(ListingVisitor.symbol).

  The @rhombus(section) that defines the symbol is what this
  visitor returned for it. Otherwise, it and the additional
  arguments are as in @secref("macho-object").

  Debugging symbols (``stabs'') are not visited.
}

@doc(
  method (lv :: ListingVisitor).elf_group(
    signature,
    members :: List,
    ~comdat: comdat :: Boolean = #true
  )
){
  Visits a section group of an ELF object, which the symbol
  @rhombus(signature) identifies.

  The @rhombus(members) are its sections, without those that
  are not visited, such as relocation sections. The
  @rhombus(comdat) argument says whether it is a COMDAT
  group.
}

@doc(
  method (lv :: ListingVisitor).elf_address_significant(
    symbols :: List
  )
){
  Visits the address-significance table of an ELF object,
  which lists the symbols whose addresses matter to the
  program.

  The table is a section of type @tt{SHT_LLVM_ADDRSIG},
  which is also visited as a section.
}

@doc(
  method (lv :: ListingVisitor).macho_indirect_symbols(
    section,
    symbols :: List
  )
){
  Visits the indirect symbols of a Mach-O section of symbol
  pointers or stubs, one for each of the section's entries.

  Each is a symbol, or @rhombus(#'local),
  @rhombus(#'absolute), or @rhombus(#'local_absolute) for an
  entry without one.
}

@//=============================================================================
@section(~tag: "disasm-visiting-lines"){Lines}

@doc(
  method (lv :: ListingVisitor).lines(section)
    :: maybe(SectionVisitor)
){
  Starts the @tech{lines} of a section. The result is a
  visitor for them, or @rhombus(#false) (as by default) to
  skip them, in which case the section is not decoded.
}

@doc(
  class SectionVisitor():
    nonfinal
){
  A @tech(~key: "disassembly visitor"){visitor} for the
  @tech{lines} of a section.

  Each method for a line receives the line's
  @rhombus(offset, ~datum) from the start of the section,
  and its @rhombus(address, ~datum).
}

@doc(
  method (sv :: SectionVisitor).label(
    offset :: Nat,
    address :: Nat,
    symbol
  )
){
  Visits the label of a @rhombus(symbol), which precedes the
  instruction or data at the same offset.
}

@doc(
  method (sv :: SectionVisitor).data(
    offset :: Nat,
    address :: Nat,
    size :: Nat,
    bytes :: maybe(ImmutableBytes),
    relocations :: List.of(Relocation),
    refs :: List.of(Ref)
  )
){
  Visits @rhombus(size) bytes that are not instructions. The
  @rhombus(bytes) are @rhombus(#false) in a section without
  contents.

  In a @tech{code section}, these are the ranges that the
  object marks as data, and any bytes that do not make up a
  whole AArch64 word. In any other section, they are all of
  the section's bytes, split at its labels.

  The @rhombus(relocations) are those that apply to the
  bytes, in order of offset. The @rhombus(refs) express
  those that have a symbolic form, such as the pointers of a
  table.
}

@doc(
  method (sv :: SectionVisitor).trailing_relocations(
    relocations :: List.of(Relocation)
  )
){
  Visits the relocations at the end of the section or past
  it, which apply to no line, such as an @tt{R_X86_64_NONE}
  that merely refers to a symbol.

  This method is called after all lines, and only if there
  are any such relocations.
}

@doc(
  method (sv :: SectionVisitor).finish()
){
  Visits the end of the section, after everything else in
  it.
}

@//=============================================================================
@section(~tag: "disasm-visiting-instructions"){Instructions}

The methods for instructions have these arguments in common:
@itemlist(
  @item{The @rhombus(relocations, ~datum) are those that
  apply to the instruction's bytes, in order of offset.},

  @item{The @rhombus(refs, ~datum) are the replacements of
  the instruction's fields, one for each relocation that has
  a symbolic form. A relocation has none if its type has
  none in LLVM's syntax (such as
  @tt{R_AARCH64_TLSDESC_CALL}), or if it does not fit the
  instruction (such as a branch relocation on an instruction
  that is not a branch).},

  @item{The @rhombus(target, ~datum) is the location of the
  instruction's PC-relative target, or @rhombus(#false) if
  it has none, or if one of the @rhombus(refs, ~datum)
  replaces it.})

The operands are those that are encoded, @italic{without}
symbolization. A visitor that needs symbolic operands can
apply the @rhombus(refs, ~datum) to them itself, as the
printers do.

An instruction can have a target if it is one of these:
@itemlist(
  @item{for AArch64, a branch, an @tt{adr} or @tt{adrp}, or
  a literal load; or},

  @item{for x86, a branch, or an instruction with a
  RIP-relative memory operand.})

What the target's location is relative to depends on what is
disassembled:

@table(
  [@elem{Format}, @elem{Section of the location}],
  [@elem{ELF}, @elem{the instruction's own, where an unrelocated target must be, although it can be outside the section's bounds}],
  [@elem{Mach-O}, @elem{the one that holds the target's address (@rhombus(target, ~datum) is @rhombus(#false) if there is none)}],
  [@elem{Raw code}, @elem{the code, even if the target is outside it}],
)

@doc(
  method (sv :: SectionVisitor).aarch64_instruction(
    offset :: Nat,
    address :: Nat,
    word :: Int.in(0, 0xFFFFFFFF),
    opcode :: Symbol,
    operands :: List,
    quirk :: maybe(Quirk),
    relocations :: List.of(Relocation),
    refs :: List.of(Ref),
    target :: maybe(Location)
  )
){
  Visits an AArch64 instruction. The @rhombus(word),
  @rhombus(opcode), @rhombus(operands), and @rhombus(quirk)
  are those that an instruction visitor of
  @rhombusmodname(rhobin/aarch64/visitor) receives.
}

@doc(
  method (sv :: SectionVisitor).x86_instruction(
    offset :: Nat,
    address :: Nat,
    bytes :: ImmutableBytes,
    mnemonic :: Symbol,
    operands :: List,
    encoding :: Encoding,
    relocations :: List.of(Relocation),
    refs :: List.of(Ref),
    target :: maybe(Location)
  )
){
  Visits an x86 instruction. The @rhombus(bytes),
  @rhombus(mnemonic), @rhombus(operands), and
  @rhombus(encoding) are those that an instruction visitor
  of @rhombusmodname(rhobin/x86/visitor) receives.
}

@doc(
  method (sv :: SectionVisitor).unknown_instruction(
    offset :: Nat,
    address :: Nat,
    bytes :: ImmutableBytes,
    relocations :: List.of(Relocation)
  )
){
  Visits bytes in code that do not encode an instruction
  that the decoder knows. For AArch64, they are a
  little-endian word.
}
