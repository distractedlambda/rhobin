#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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
  A @tech(~key: "ELF visitor"){visitor} for an object.
  @secref("elf-visitors") describes what its methods have in
  common.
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
  Visits the properties of the object in its ELF header,
  before anything else. It must be called only once.

  The @rhombus(cls) and @rhombus(byte_order) determine the
  file's encoding: whether it is 32-bit or 64-bit, and
  whether it is little-endian or big-endian. The other
  arguments are fields of the header:

  @table(
    [@elem{Argument}, @elem{Field}],
    [@rhombus(machine), @tt{e_machine}],
    [@rhombus(os_abi), @tt{EI_OSABI}],
    [@rhombus(abi_version), @tt{EI_ABIVERSION}],
    [@rhombus(flags), @tt{e_flags}],
  )
}

@doc(
  method (ov :: ObjectVisitor).finish()
){
  Visits the end of the object, after everything else.

  A builder writes the object when this is called, and
  returns @rhombus(#void). The result of @rhombus(decode) is
  whatever this method returns.
}

@//=============================================================================
@section(~tag: "elf-visiting-sections"){Sections}

There is a method for each kind of section, which returns
what stands for the section. Those for string tables, symbol
tables, section groups, and relocations are in the sections
that follow. These arguments mean the same for all of them:
@itemlist(
  @item{The @rhombus(name, ~datum) is the section's name.},

  @item{The @rhombus(~flags) are the section's flags
  (@tt{sh_flags}).},

  @item{The @rhombus(~address) is the section's address
  (@tt{sh_addr}), which is always @rhombus(0) in typical
  relocatable objects.},

  @item{The @rhombus(~alignment) is the section's required
  alignment (@tt{sh_addralign}), both when the section is
  loaded and for its contents in the file. It must be
  @rhombus(0) or a power of two, where both @rhombus(0) and
  @rhombus(1) mean ``no alignment''.})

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
){
  Visits a section whose contents are not interpreted: code,
  data, debug information, notes, and any type of section
  that no other method is for.

  @itemlist(
    @item{The @rhombus(type) is the section's type
    (@tt{sh_type}).},

    @item{The @rhombus(entry_size) is the size of each entry
    (@tt{sh_entsize}), for a section that holds a table of
    entries of a fixed size, or else @rhombus(0).},

    @item{The @rhombus(info) is a number whose meaning
    depends on the section type (@tt{sh_info}). For types
    where it refers to a section, it is an ELF section
    index, which counts sections from @rhombus(1).},

    @item{The @rhombus(content) is an
    @rhombus(ImmutableBytes, ~annot) when @rhombus(decode)
    passes it, and a builder copies it if it is mutable.})

  A section that this one refers to with @tt{sh_link} is
  visited separately, by @rhombus(ObjectVisitor.set_link).
}

@doc(
  method (ov :: ObjectVisitor).set_link(
    section :: Section,
    link :: Section
  )
){
  Visits a reference from a @rhombus(section) to the section
  @rhombus(link) (@tt{sh_link}), such as that of a section
  with the @rhombus(#'link_order) flag.

  The @rhombus(section) must be one that
  @rhombus(ObjectVisitor.section) visited. The other kinds
  of sections have methods of their own for what they refer
  to.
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
  memory, but no space in the file (@tt{SHT_NOBITS}), such
  as @tt{.bss}.
}

@//=============================================================================
@section(~tag: "elf-visiting-tables"){String and Symbol Tables}

@doc(
  method (ov :: ObjectVisitor).string_table(
    name :: Bytes || ReadableString,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1
  )
){
  Visits a string table (@tt{SHT_STRTAB}), whose contents
  are the names that belong in it:
  @itemlist(
    @item{those of the object's sections, if
    @rhombus(ObjectVisitor.set_section_names) chooses it;
    and},

    @item{those of a symbol table's symbols, if
    @rhombus(ObjectVisitor.set_string_table) chooses it for
    that table.})

  A single string table can serve all of these purposes, as
  is typical of the objects that LLVM produces.

  A builder supplies string tables for names that have none
  (see @secref("elf-builder-supplied")), so a compiler needs
  this method only to control where string tables are, or
  what they are called.
}

@doc(
  method (ov :: ObjectVisitor).set_section_names(
    string_table :: Section
  )
){
  Chooses the @rhombus(string_table) that holds the names of
  the object's sections (@tt{e_shstrndx}).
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
  visited later, with @rhombus(ObjectVisitor.symbol).

  A typical object has one, named @tt{.symtab}, with an
  alignment of @rhombus(8) (or @rhombus(4) for a 32-bit
  object).
}

@doc(
  method (ov :: ObjectVisitor).set_string_table(
    symbol_table :: Section,
    string_table :: Section
  )
){
  Chooses the @rhombus(string_table) that holds the names of
  a @rhombus(symbol_table)'s symbols. It must be called at
  most once for each symbol table.
}

@doc(
  method (ov :: ObjectVisitor).symbol_index_table(
    name :: Bytes || ReadableString,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1
  )
){
  Visits a table of extended section indices
  (@tt{SHT_SYMTAB_SHNDX}), whose contents follow from the
  sections of a symbol table's symbols.
  @rhombus(ObjectVisitor.set_symbol_table) must choose that
  symbol table.

  A symbol table needs one of these if any of its symbols is
  defined in a section whose ELF index, which counts
  sections from @rhombus(1), is @rhombus(0xFF00)
  (@tt{SHN_LORESERVE}) or greater. That can happen only in
  objects with many sections. A builder supplies the table
  in that case (see @secref("elf-builder-supplied")).
}

@doc(
  method (ov :: ObjectVisitor).set_symbol_table(
    symbol_index_table :: Section,
    symbol_table :: Section
  )
){
  Chooses the @rhombus(symbol_table) that a table of
  extended section indices is for. A symbol table must have
  at most one such table.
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
  Visits a symbol of the @rhombus(symbol_table), and returns
  what stands for it.

  The @rhombus(section) is where the symbol is defined:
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

  The other arguments are the symbol's properties:
  @itemlist(
    @item{The @rhombus(value) is the symbol's offset in the
    section that defines it, the alignment of a
    @rhombus(#'common) symbol, or the value of an
    @rhombus(#'absolute) one (@tt{st_value}).},

    @item{The @rhombus(size) is the size in bytes of what
    the symbol stands for, or @rhombus(0) if it has none or
    it is unknown (@tt{st_size}).},

    @item{The @rhombus(type) and @rhombus(binding) are
    stored together in @tt{st_info}.},

    @item{The @rhombus(visibility) and @rhombus(other) are
    stored together in @tt{st_other}. The @rhombus(other)
    holds the processor-specific bits, and its two low bits
    (which hold the visibility) must be 0.})
}

@//=============================================================================
@section(~tag: "elf-visiting-groups"){Section Groups}

@doc(
  method (ov :: ObjectVisitor).group_section(
    name :: Bytes || ReadableString,
    ~flags: flags :: Set.of(SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1
  )
){
  Visits a section group (@tt{SHT_GROUP}), a set of sections
  that a linker keeps or discards as a unit.
  @rhombus(ObjectVisitor.set_group) must visit its contents
  later.

  ELF requires the group's section to come before those of
  its members, which a builder does not check.
}

@doc(
  method (ov :: ObjectVisitor).set_group(
    group_section :: Section,
    symbol_table :: Section,
    signature :: Symbol,
    members :: List.of(Section),
    ~comdat: comdat :: Boolean = #true
  )
){
  Visits the contents of a section group.

  @itemlist(
    @item{The @rhombus(signature) is the symbol that
    identifies the group, which must be one of the
    @rhombus(symbol_table).},

    @item{The @rhombus(members) are the sections in the
    group, which typically have the @rhombus(#'group)
    flag.},

    @item{If @rhombus(comdat) is true, the group is a COMDAT
    group (@tt{GRP_COMDAT}): among those with the same
    signature, a linker keeps only one.})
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
){
  Visits a section of relocations, which are visited later,
  with @rhombus(ObjectVisitor.relocations).

  The @rhombus(rela) determines the section's type, and
  where the addends of its relocations are:

  @table(
    [@rhombus(rela), @elem{Type}, @elem{Addends}],
    [@rhombus(#true), @tt{SHT_RELA}, @elem{stored in each relocation}],
    [@rhombus(#false), @tt{SHT_REL}, @elem{implicit in the target section's contents}],
  )

  Relocation sections in typical objects have the
  @rhombus(#'info_link) flag, but a builder does
  @italic{not} add it automatically.
}

@doc(
  method (ov :: ObjectVisitor).relocations(
    relocation_section :: Section,
    symbol_table :: Section,
    target :: Section
  ) :: maybe(RelocationVisitor)
){
  Starts the relocations of a @rhombus(relocation_section),
  which apply to the section @rhombus(target) and refer to
  symbols of the @rhombus(symbol_table). The result is a
  visitor for them, or @rhombus(#false) (the default) to
  skip them.

  A builder returns a @rhombus(RelocationBuilder, ~class).
  This method must be called exactly once for each
  relocation section, even if there are no relocations.
}

@doc(
  class RelocationVisitor():
    nonfinal
){
  A @tech(~key: "ELF visitor"){visitor} for the relocations
  of a section.
}

@doc(
  method (rv :: RelocationVisitor).relocation(
    offset :: Nat,
    type :: Nat,
    symbol :: maybe(Symbol) = #false,
    addend :: Int = 0
  )
){
  Visits a relocation: an instruction to adjust the target
  section's contents at @rhombus(offset), using the value of
  the @rhombus(symbol) (if any) and the @rhombus(addend).

  @itemlist(
    @item{The @rhombus(type) determines how to adjust them,
    and is a number whose meaning depends on the machine.},

    @item{The @rhombus(symbol) must be one of the symbol
    table that @rhombus(ObjectVisitor.relocations)
    received.},

    @item{The @rhombus(addend) must be @rhombus(0) if the
    relocation section has implicit addends.})

  In a 32-bit object, the @rhombus(type) must fit in 8 bits,
  and the symbol's index in 24 bits.
}

@doc(
  method (rv :: RelocationVisitor).finish()
){
  Visits the end of a section's relocations, after all of
  them. Its result is ignored.
}
