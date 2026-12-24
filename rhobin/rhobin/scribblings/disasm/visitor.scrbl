#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/visitor.Quirk
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/relocation open
      rhobin/disasm/target open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhobin/elf/header open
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
  object (or raw code), whose methods this section
  describes. By default, a method that is specific to a
  format calls the general method that it is documented
  with, if any, and returns its result. Every other method
  does nothing and returns @rhombus(#false), except that
  @rhombus(ListingVisitor.finish) returns @rhombus(#void).

  The annotations that are shown for the arguments of a
  method are those of the arguments that
  @rhombus(disassemble) and @rhombus(disassemble_raw) pass,
  which always include every argument, and that the printers
  require; the methods of @rhombus(ListingVisitor, ~class)
  and @rhombus(SectionVisitor, ~class) themselves accept
  anything. Arguments without annotations are what the
  visitor returned for a section or symbol.
}

@doc(
  method (lv :: ListingVisitor).set_target(
    format :: Format,
    arch :: Arch
  )
  method (lv :: ListingVisitor).set_elf_target(
    arch :: Arch,
    ~cls: cls :: Any.of(#'elf32, #'elf64) = #'elf64,
    ~byte_order: byte_order :: Any.of(#'little, #'big) = #'little
  )
  method (lv :: ListingVisitor).set_macho_target(
    arch :: Arch,
    ~cls: cls :: Any.of(#'macho32, #'macho64) = #'macho64,
    ~byte_order: byte_order :: Any.of(#'little, #'big) = #'little,
    ~flags: flags :: Set = Set{}
  )
){
  Visits what is disassembled, before everything else. An
  ELF or Mach-O object is visited with the method for its
  format, which calls @rhombus(ListingVisitor.set_target) by
  default, and raw code is visited with
  @rhombus(ListingVisitor.set_target) itself.

  The @rhombus(cls), @rhombus(byte_order), and
  @rhombus(flags) are those of the object's header (see
  @secref("elf-visitor") and @secref("macho-visitor")).
}

@doc(
  method (lv :: ListingVisitor).macho_build_version(
    platform :: Platform,
    min_os :: Version,
    ~sdk: sdk :: Version = Version(0),
    ~tools: tools :: List.of(BuildTool) = []
  )
  method (lv :: ListingVisitor).macho_version_min(
    platform :: VersionMinPlatform,
    min_os :: Version,
    ~sdk: sdk :: Version = Version(0)
  )
){
  Visits a platform that a Mach-O object is for, with the
  versions of the operating system and SDK, as in
  @secref("macho-visitor").
}

@doc(
  method (lv :: ListingVisitor).finish()
){
  Visits the end, after everything else.
  @rhombus(disassemble) and @rhombus(disassemble_raw) return
  whatever this method does.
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
  Visits a section, where @rhombus(name) is its name as
  tools print it: the segment's name and the section's name
  with a comma between them (as in @tt{__TEXT,__text}) for
  Mach-O, and just the section's name otherwise. The result
  stands for the section.

  The @rhombus(index) is that of the section in the object,
  counting from @rhombus(0). For ELF, it counts all sections
  but the ``null'' one, including those that are not
  visited, so it is one less than ELF's own section index.
  The @rhombus(address) and @rhombus(size) are the
  section's address and its size in memory, and
  @rhombus(code) says whether it is a @tech{code section}.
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
  method (lv :: ListingVisitor).set_elf_link(section, link)
){
  Visits a section of an ELF object, and later, the section
  that it links to, if that is visited, too. The former
  calls @rhombus(ListingVisitor.section) by default.

  The additional arguments are as for
  @rhombus(ObjectVisitor.section), except that the
  @rhombus(type) is @rhombus(#'nobits) for a section without
  contents.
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
  Visits a section of a Mach-O object, and by default, calls
  @rhombus(ListingVisitor.section) with its full name. The
  additional arguments are as in @secref("macho-visitor").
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

  The @rhombus(location) is where the symbol's label is, or
  @rhombus(#false) for a symbol without a label (see
  @secref("disasm-lines")). The @rhombus(address) is the
  symbol's address, or @rhombus(#false) for one that is not
  defined in the object, or that has yet to be allocated.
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
  Visits a symbol of an ELF or Mach-O object, and by
  default, calls @rhombus(ListingVisitor.symbol).

  The additional arguments are as in
  @secref("elf-visitor") and @secref("macho-visitor"), where
  the @rhombus(section) that defines a symbol is what this
  visitor returned for it, or @rhombus(#false) if the
  section is not visited (such as a string table). Debugging
  symbols (``stabs'') of Mach-O objects are not visited.
}

@doc(
  method (lv :: ListingVisitor).elf_group(
    signature,
    members :: List,
    ~comdat: comdat :: Boolean = #true
  )
){
  Visits a section group of an ELF object, which is
  identified by the symbol @rhombus(signature), and has the
  sections @rhombus(members) (leaving out those that are not
  visited, such as relocation sections).
}

@doc(
  method (lv :: ListingVisitor).elf_address_significant(
    symbols :: List
  )
){
  Visits the address-significance table of an ELF object (a
  section of type @tt{SHT_LLVM_ADDRSIG}, which is also
  visited as a section), which lists symbols whose addresses
  matter to the program.
}

@doc(
  method (lv :: ListingVisitor).macho_indirect_symbols(
    section,
    symbols :: List
  )
){
  Visits the indirect symbols of a Mach-O section of symbol
  pointers or stubs, one for each of its entries. Each is a
  symbol, or @rhombus(#'local), @rhombus(#'absolute), or
  @rhombus(#'local_absolute) for an entry without one.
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
  A visitor for the lines of a section, whose methods do
  nothing by default, and whose results are ignored. Each
  method for a line receives the line's @rhombus(offset)
  from the start of the section, and its @rhombus(address).
}

@doc(
  method (sv :: SectionVisitor).label(
    offset :: Nat,
    address :: Nat,
    symbol
  )
){
  Visits the label of a symbol, which precedes the
  instruction or data at the same offset.
}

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
  Visits an instruction for AArch64 or x86, whose
  @rhombus(word), @rhombus(opcode), @rhombus(operands), and
  so on are those that an instruction visitor of
  @rhombusmodname(rhobin/aarch64/visitor) or
  @rhombusmodname(rhobin/x86/visitor) receives; in
  particular, the @rhombus(operands) are those that are
  encoded, @italic{without} symbolization.

  The @rhombus(relocations) are those that apply to the
  instruction's bytes, in order of offset, and the
  @rhombus(refs) are the replacements of its fields, one for
  each relocation that has a symbolic form. A relocation
  with no @rhombus(Ref, ~class) is one whose type has no
  symbolic form in LLVM's syntax (such as
  @tt{R_AARCH64_TLSDESC_CALL}), or one that does not fit its
  instruction (such as a branch relocation on an instruction
  that is not a branch).

  The @rhombus(target) is the location of the instruction's
  PC-relative target, if it has one that no reference
  replaces: that of a branch, an @tt{adr} or @tt{adrp}, or a
  literal load for AArch64, and that of a branch or a
  RIP-relative memory operand for x86. In an ELF object, the
  location is always in the instruction's own section (where
  an unrelocated target must be), but possibly outside its
  bounds; in a Mach-O object, it is in the section that
  holds the target's address, and the @rhombus(target) is
  @rhombus(#false) when no section does; and in raw code, it
  is relative to the start of the code, even when it is
  outside the code.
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
  Visits bytes that are not instructions, of which there are
  @rhombus(size): the @rhombus(bytes) themselves, or
  @rhombus(#false) in a section without contents. In a
  @tech{code section}, these are the ranges that the object
  marks as data, and bytes that do not make up a whole
  instruction; in any other section, they are all of the
  section's bytes, split at its labels.

  The @rhombus(relocations) are those that apply to the
  bytes, in order of offset, and the @rhombus(refs) express
  those that have a symbolic form, such as the pointers of a
  table.
}

@doc(
  method (sv :: SectionVisitor).trailing_relocations(
    relocations :: List.of(Relocation)
  )
){
  Visits the relocations at the end of the section or past
  it, which apply to no line (such as an
  @tt{R_X86_64_NONE} that merely refers to a symbol), after
  all lines. This method is called only if there are any.
}

@doc(
  method (sv :: SectionVisitor).finish()
){
  Visits the end of the section, after everything else in
  it.
}
