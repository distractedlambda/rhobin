#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/handle open
      rhobin/elf/header open
      rhobin/elf/section open
      rhobin/elf/symbol open
      rhobin/elf/visitor open
      rhombus open:
        except: Symbol)

@title(~tag: "elf-visitor"){Object Visitors}

@docmodule(~open, rhobin/elf/visitor)

@doc(
  class ObjectVisitor():
    nonfinal
){
  A @tech(~key: "ELF visitor"){visitor} for an object, whose
  methods this section describes. Each does nothing and
  returns @rhombus(#false) by default, except that
  @rhombus(ObjectVisitor.finish) returns @rhombus(#void).

  The annotations that are shown for the arguments of a
  method are those that an @rhombus(ObjectBuilder, ~class)
  requires, and those of the arguments that
  @rhombus(decode) passes; the methods of
  @rhombus(ObjectVisitor, ~class) and
  @rhombus(RelocationVisitor, ~class) themselves accept
  anything. The annotations @rhombus(Section, ~annot) and
  @rhombus(Symbol, ~annot) are meant for a builder: they are
  for the arguments that other methods returned, which
  another visitor receives in the form that it chose.
}

@doc(
  method (ov :: ObjectVisitor).set_header(
    machine :: Machine,
    ~cls: cls :: Class = #'elf64,
    ~byte_order: byte_order :: ByteOrder = #'little,
    ~os_abi: os_abi :: OsAbi = #'none,
    ~abi_version: abi_version :: Byte = 0,
    ~flags: flags :: Int.in(0, 0xFFFFFFFF) = 0
  )
){
  Visits the properties of the object in its header, before
  anything else.

  The @rhombus(cls) and @rhombus(byte_order) determine the
  file's encoding (32-bit or 64-bit, and little-endian or
  big-endian, respectively). The @rhombus(os_abi),
  @rhombus(abi_version), @rhombus(machine), and
  @rhombus(flags) correspond directly to the ELF header's
  @tt{EI_OSABI}, @tt{EI_ABIVERSION}, @tt{e_machine}, and
  @tt{e_flags} fields.
}

@doc(
  method (ov :: ObjectVisitor).finish()
){
  Visits the end of the object, after everything else. A
  builder writes the object when this is called, and returns
  @rhombus(#void); @rhombus(decode) returns whatever this
  method does.
}

@//=============================================================================
@section(~tag: "elf-visiting-sections"){Sections}

@doc(
  method (ov :: ObjectVisitor).section(
    name :: Bytes || ReadableString,
    ~type: type :: SectionType = #'progbits,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1,
    ~entry_size: entry_size :: Nat = 0,
    ~info: info :: Int.in(0, 0xFFFFFFFF) = 0,
    ~content: content :: Bytes = #""
  )
  method (ov :: ObjectVisitor).set_link(
    section :: Section,
    link :: Section
  )
){
  Visits a @deftech{section} whose contents are not
  interpreted. This covers code, data, debug information,
  and notes, as well as any section type that no other
  method is for.

  The @rhombus(type) and @rhombus(flags) are the section's
  type and flags (@tt{sh_type} and @tt{sh_flags}), and the
  @rhombus(address) is its address (which is always
  @rhombus(0) in typical relocatable objects). The
  @rhombus(alignment) is the section's required alignment,
  and for a builder, it must be either @rhombus(0) or a
  power of two (where both @rhombus(0) and @rhombus(1) mean
  ``no alignment''); it applies both when the section is
  loaded and to the placement of the section's contents
  within the file. These arguments mean the same for all
  kinds of sections.

  The @rhombus(info) is a plain number (ELF's
  @tt{sh_info}), since its meaning depends on the section
  type; for types where it refers to a section, it holds an
  ELF section index, which counts sections from
  @rhombus(1). The section that a section refers to with
  @tt{sh_link}, such as one with the
  @rhombus(#'link_order) flag, is visited separately, by
  @rhombus(ObjectVisitor.set_link).

  The @rhombus(content) is an
  @rhombus(ImmutableBytes, ~annot) when @rhombus(decode)
  passes it, and a builder copies it if it is mutable.
}

@doc(
  method (ov :: ObjectVisitor).nobits_section(
    name :: Bytes || ReadableString,
    size :: Nat,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1
  )
){
  Visits a section that occupies @rhombus(size) bytes in
  memory, but no space in the file (@tt{SHT_NOBITS});
  @tt{.bss} is the most common example.
}

@doc(
  method (ov :: ObjectVisitor).string_table(
    name :: Bytes || ReadableString,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1
  )
  method (ov :: ObjectVisitor).set_section_names(
    string_table :: Section
  )
  method (ov :: ObjectVisitor).set_string_table(
    symbol_table :: Section,
    string_table :: Section
  )
){
  Visits a string table (@tt{SHT_STRTAB}), whose contents
  are the names that belong in it: those of the object's
  sections, if @rhombus(ObjectVisitor.set_section_names)
  chooses it (as ELF's @tt{e_shstrndx} does), and those of a
  symbol table's symbols, if
  @rhombus(ObjectVisitor.set_string_table) chooses it for
  that table. A single string table can serve all of these
  purposes, as is typical for LLVM-produced objects.

  A builder supplies string tables for names that have none
  (see @rhombus(ObjectBuilder, ~class)), so a compiler needs
  these methods only to control where string tables are, or
  what they are called. It is an error to choose a string
  table for the same symbol table twice.
}

@doc(
  method (ov :: ObjectVisitor).symbol_table(
    name :: Bytes || ReadableString,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1
  )
){
  Visits a symbol table (@tt{SHT_SYMTAB}), whose symbols are
  visited later, with @rhombus(ObjectVisitor.symbol). A
  typical object has one, named @tt{.symtab}, with an
  alignment of @rhombus(8) (or @rhombus(4) for a 32-bit
  object).
}

@doc(
  method (ov :: ObjectVisitor).symbol_index_table(
    name :: Bytes || ReadableString,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1
  )
  method (ov :: ObjectVisitor).set_symbol_table(
    symbol_index_table :: Section,
    symbol_table :: Section
  )
){
  Visits a table of extended section indices
  (@tt{SHT_SYMTAB_SHNDX}), and the symbol table that it is
  for, which can have only one. The contents of the table
  follow from the sections of the symbols.

  A symbol table needs one of these iff any of its symbols
  is defined in a section whose ELF index is
  @tt{SHN_LORESERVE} (@rhombus(0xFF00)) or greater, which
  can happen in objects with many sections. A builder
  supplies it in that case.
}

@doc(
  method (ov :: ObjectVisitor).group_section(
    name :: Bytes || ReadableString,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1
  )
  method (ov :: ObjectVisitor).set_group(
    group_section :: Section,
    symbol_table :: Section,
    signature :: Symbol,
    members :: List.of(Section),
    ~comdat: comdat :: Boolean = #true
  )
){
  Visits a section group (@tt{SHT_GROUP}), and later, its
  contents. The @rhombus(members) are sections that a linker
  keeps or discards as a unit (and which typically have the
  @rhombus(#'group) flag). ELF requires the group's section
  to come before those of its members, which a builder does
  not check.

  The @rhombus(signature) is a symbol of the
  @rhombus(symbol_table), and @rhombus(comdat) determines
  whether the group is a COMDAT group; among COMDAT groups
  with the same signature, a linker keeps only one.
}

@//=============================================================================
@section(~tag: "elf-visiting-symbols"){Symbols}

@doc(
  method (ov :: ObjectVisitor).symbol(
    symbol_table :: Section,
    name :: Bytes || ReadableString,
    ~section: section :: (Section
                            || Any.of(#'undefined, #'absolute,
                                      #'common)
                            || ReservedSection) = #'undefined,
    ~value: value :: Nat = 0,
    ~size: size :: Nat = 0,
    ~type: type :: SymbolType = #'notype,
    ~binding: binding :: SymbolBinding = #'local,
    ~visibility: visibility :: SymbolVisibility = #'default,
    ~other: other :: Byte = 0
  )
){
  Visits a symbol of the @rhombus(symbol_table).

  The @rhombus(section) is where the symbol is defined,
  which is one of the following:
  @itemlist(
    @item{a section, by what a method returned for it;},

    @item{@rhombus(#'undefined) (@tt{SHN_UNDEF}), for a
    symbol that is not defined in the object;},

    @item{@rhombus(#'absolute) (@tt{SHN_ABS}), for a symbol
    whose value is not relative to any section;},

    @item{@rhombus(#'common) (@tt{SHN_COMMON}), for a common
    symbol that has yet to be allocated; or},

    @item{a @rhombus(ReservedSection, ~class), for any other
    reserved index.})

  The @rhombus(type) and @rhombus(binding) are stored
  together in ELF's @tt{st_info}, while the
  @rhombus(visibility) and @rhombus(other) are stored
  together in @tt{st_other}. More specifically, the
  @rhombus(other) holds the processor-specific bits of
  @tt{st_other}, and its two low bits (which hold the
  visibility) must be @rhombus(0).
}

@//=============================================================================
@section(~tag: "elf-visiting-relocations"){Relocations}

@doc(
  method (ov :: ObjectVisitor).relocation_section(
    name :: Bytes || ReadableString,
    ~rela: rela :: Boolean = #true,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1
  )
  method (ov :: ObjectVisitor).relocations(
    relocation_section :: Section,
    symbol_table :: Section,
    target :: Section
  ) :: maybe(RelocationVisitor)
){
  Visits a section of relocations, and later, starts the
  relocations themselves, which apply to the section
  @rhombus(target) and refer to symbols of the
  @rhombus(symbol_table). The result of the latter is a
  visitor for them, or @rhombus(#false) (as by default) to
  skip them.

  When @rhombus(rela) is @rhombus(#true), the section has
  type @tt{SHT_RELA}, and each relocation stores its own
  addend. Otherwise, the section has type @tt{SHT_REL}, the
  addends are implicit in the target section's contents, and
  each relocation is visited with an addend of @rhombus(0).

  Relocation sections in typical objects have the
  @rhombus(#'info_link) flag, but a builder does
  @italic{not} add it automatically. A builder returns a
  @rhombus(RelocationBuilder, ~class), and requires
  @rhombus(ObjectVisitor.relocations) to be called exactly
  once for each relocation section, even if there are no
  relocations.
}

@doc(
  class RelocationVisitor():
    nonfinal
){
  A visitor for the relocations of a section, whose methods
  do nothing by default.
}

@doc(
  method (rv :: RelocationVisitor).relocation(
    offset :: Nat,
    type :: Nat,
    symbol :: maybe(Symbol) = #false,
    addend :: Int = 0
  )
){
  Visits a relocation; that is, an instruction to adjust the
  target section's contents at @rhombus(offset), in the
  manner specified by the processor-specific @rhombus(type),
  using the value of the @rhombus(symbol) (if any) and the
  @rhombus(addend).

  In a 32-bit object, the @rhombus(type) must fit in 8 bits,
  and the symbol's index in 24 bits.
}

@doc(
  method (rv :: RelocationVisitor).finish()
){
  Visits the end of a section's relocations, after all of
  them. Its result is ignored.
}
