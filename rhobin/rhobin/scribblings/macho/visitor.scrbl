#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/command open
      rhobin/macho/decode open
      rhobin/macho/handle open
      rhobin/macho/header open
      rhobin/macho/section open
      rhobin/macho/symbol open
      rhobin/macho/visitor open
      rhombus open:
        except: Symbol)

@title(~tag: "macho-object"){Object Visitors}

@docmodule(~open, rhobin/macho/visitor)

@doc(
  class ObjectVisitor():
    nonfinal
){
  A @tech(~key: "Mach-O visitor"){visitor} for an object,
  whose methods this section describes. Each does nothing
  and returns @rhombus(#false) by default, except that
  @rhombus(ObjectVisitor.finish) returns @rhombus(#void).

  The annotations that are shown for the arguments of a
  method are those that an @rhombus(ObjectBuilder, ~class)
  requires, and those of the arguments that @rhombus(decode)
  passes; the methods of @rhombus(ObjectVisitor, ~class) and
  @rhombus(RelocationVisitor, ~class) themselves accept
  anything. The annotations @rhombus(Segment, ~annot),
  @rhombus(Section, ~annot), and @rhombus(Symbol, ~annot)
  are meant for the builder: they are for the arguments that
  other methods returned, which another visitor receives in
  the form that it chose. Similarly, the errors described
  for a method are those of the builder.
}

@doc(
  method (v :: ObjectVisitor).set_header(
    cpu_type :: CpuType,
    ~cls: cls :: Class = #'macho64,
    ~byte_order: byte_order :: ByteOrder = #'little,
    ~cpu_subtype: cpu_subtype :: Int.in(0, 0xFFFFFFFF) = 0,
    ~flags: flags :: Set.of(HeaderFlag) = Set{}
  )
){
  Visits the header, before everything else.

  The @rhombus(cls) and @rhombus(byte_order) determine the
  file's encoding (32-bit or 64-bit, and little-endian or
  big-endian, respectively), and therefore its magic number.
  The @rhombus(cpu_type), @rhombus(cpu_subtype), and
  @rhombus(flags) correspond directly to the Mach-O header's
  @tt{cputype}, @tt{cpusubtype}, and @tt{flags} fields; the
  @rhombus(cpu_subtype) is kept as a plain number, since its
  meaning depends on the @rhombus(cpu_type), and it includes
  any capability bits in its high byte. Typical objects have
  the @rhombus(#'subsections_via_symbols) flag, but the
  builder does @italic{not} add it automatically.

  @margin_note{The ``all'' subtype is @rhombus(0) for most
  CPU types, but @rhombus(3) for @rhombus(#'x86) and
  @rhombus(#'x86_64).}
}

@doc(
  method (v :: ObjectVisitor).finish()
){
  Visits the end of the object, after everything else. The
  builder writes the object when this is called, and returns
  @rhombus(#void); @rhombus(decode) returns whatever this
  method does.
}

@//=============================================================================
@section(~tag: "macho-commands"){Load Commands}

The @deftech{load commands} of an object are visited in the
order in which they appear in the file. The sections of a
segment command, which are a part of it, are visited after
it, and before the next command (see
@secref("macho-sections")).

@doc(
  method (v :: ObjectVisitor).segment(
    name :: Bytes || ReadableString = #"",
    ~max_protection: max_protection :: Int.in(0, 0xFFFFFFFF) = 7,
    ~initial_protection: initial_protection :: Int.in(0, 0xFFFFFFFF) = 7,
    ~flags: flags :: Int.in(0, 0xFFFFFFFF) = 0
  )
){
  Visits a segment (@tt{LC_SEGMENT} or @tt{LC_SEGMENT_64},
  depending on whether the object is a 32-bit or 64-bit
  one).

  A relocatable object typically has a single segment, whose
  @rhombus(name) is empty and whose protections are
  read-write-execute (@rhombus(7)); each section then has
  the name of the segment that it belongs to once linked.
  The segment's address, size, and file range are not
  visited; the builder computes them to cover the addresses
  and file contents of the segment's sections.
}

@doc(
  method (v :: ObjectVisitor).symbol_table()
){
  Visits the command for the symbol table (@tt{LC_SYMTAB}),
  whose symbols are visited later (see
  @secref("macho-symbols")). An object has at most one.

  The builder makes the string table from the names of the
  symbols. Each distinct name is stored only once, and a
  name that is a suffix of another shares its storage. It
  supplies this command if it is needed but missing.
}

@doc(
  method (v :: ObjectVisitor).dynamic_symbol_table()
){
  Visits the command for the dynamic symbol table
  (@tt{LC_DYSYMTAB}). An object has at most one. In a
  relocatable object, this command records two things: the
  ranges of the symbol table that hold local symbols,
  defined external symbols, and undefined external symbols,
  and the indirect symbol table (see
  @rhombus(ObjectVisitor.set_indirect_symbols)). The builder
  computes both, and supplies this command if it is needed
  but missing.

  More specifically, a symbol is @italic{local} if it is a
  stab or is not external; it is @italic{undefined} if it is
  external and its section is @rhombus(#'undefined) or
  @rhombus(#'prebound); and it is @italic{defined}
  otherwise. When an object has a dynamic symbol table, all
  local symbols precede all defined symbols, which precede
  all undefined symbols.

  A symbol whose section is an @rhombus(Alias, ~class) can
  instead count as undefined, whether or not it is external,
  since it stands for a symbol defined elsewhere. If the
  symbols are not already in order, the builder puts such a
  symbol among the undefined ones, as LLVM's assembler does;
  decoding accepts either choice, since tools differ.
}

@doc(
  method (v :: ObjectVisitor).build_version(
    platform :: Platform,
    min_os :: Version,
    ~sdk: sdk :: Version = Version(0),
    ~tools: tools :: List.of(BuildTool) = []
  )
){
  Visits the platform and minimum OS version that the object
  was built for (@tt{LC_BUILD_VERSION}), along with the SDK
  version (where @rhombus(Version(0)) means ``not
  applicable''), and the versions of any @rhombus(tools)
  that built it.
}

@doc(
  method (v :: ObjectVisitor).version_min(
    platform :: VersionMinPlatform,
    min_os :: Version,
    ~sdk: sdk :: Version = Version(0)
  )
){
  Visits the older form of
  @rhombus(ObjectVisitor.build_version), which is used for
  OS versions that predate it (such as macOS versions before
  10.14). The @rhombus(platform) determines the command's
  type: @tt{LC_VERSION_MIN_MACOSX},
  @tt{LC_VERSION_MIN_IPHONEOS}, @tt{LC_VERSION_MIN_TVOS}, or
  @tt{LC_VERSION_MIN_WATCHOS}.
}

@doc(
  method (v :: ObjectVisitor).linker_option(
    options :: List.of(Bytes || ReadableString)
  )
){
  Visits command-line options for a linker
  (@tt{LC_LINKER_OPTION}), such as
  @rhombus([#"-framework", #"Foundation"]), which compilers
  emit for autolinking.
}

@doc(
  method (v :: ObjectVisitor).link_edit_data(
    type :: CommandType,
    content :: Bytes
  )
){
  Visits a command that refers to data elsewhere in the file
  (a @tt{linkedit_data_command}), whose @rhombus(content) is
  raw bytes. In relocatable objects, the typical
  @rhombus(type)s are @rhombus(#'data_in_code) and
  @rhombus(#'linker_optimization_hint).

  The @rhombus(type) must be one whose command has this
  layout; that is, one of @rhombus(#'code_signature),
  @rhombus(#'segment_split_info),
  @rhombus(#'function_starts), @rhombus(#'data_in_code),
  @rhombus(#'dylib_code_sign_drs),
  @rhombus(#'linker_optimization_hint),
  @rhombus(#'dyld_exports_trie),
  @rhombus(#'dyld_chained_fixups), or
  @rhombus(#'atom_info).
}

@doc(
  method (v :: ObjectVisitor).raw_command(
    type :: CommandType,
    content :: Bytes
  )
){
  Visits any other command, such as one of type
  @rhombus(#'uuid), whose @rhombus(content) (the bytes that
  follow its @tt{cmd} and @tt{cmdsize} fields) is raw.

  The @rhombus(type) must not be that of a command that
  another method visits, and the length of
  @rhombus(content) must be a multiple of 4 in a 32-bit
  object, and of 8 in a 64-bit object, since the size of
  every load command is.
}

@//=============================================================================
@section(~tag: "macho-sections"){Sections}

@doc(
  method (v :: ObjectVisitor).section(
    segment :: Segment,
    segment_name :: Bytes || ReadableString,
    name :: Bytes || ReadableString,
    ~type: type :: SectionType = #'regular,
    ~attributes: attributes :: Set.of(SectionAttribute) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: PosInt = 1,
    ~reserved2: reserved2 :: Int.in(0, 0xFFFFFFFF) = 0,
    ~content: content :: Bytes = #""
  )
){
  Visits a section whose contents occupy space in the file,
  and which is part of the @rhombus(segment) command. The
  @rhombus(content) is kept as raw bytes, and any
  relocations, which are the adjustments to make to it once
  linked, are visited later (see
  @rhombus(ObjectVisitor.relocations)).

  The @rhombus(segment_name) and @rhombus(name) are the
  names of the section's segment and of the section itself
  (such as @rhombus(#"__TEXT") and @rhombus(#"__text")),
  each of which must fit in 16 bytes. The @rhombus(type) and
  @rhombus(attributes) are the low 8 bits and the high 24
  bits of the section's flags, where the @rhombus(type) must
  not be a zero-fill type (see
  @rhombus(ObjectVisitor.zerofill_section)).

  The @rhombus(address) is the section's address; unlike in
  typical ELF objects, sections in typical Mach-O objects
  have distinct addresses, which relocations against
  sections rely on. The @rhombus(alignment) is the section's
  required alignment, and must be a power of two that fits
  in the object's address size; it applies both when the
  section is loaded and (up to the size of a pointer) to the
  placement of the section's contents within the file.

  The @rhombus(reserved2) is the size of each stub in a
  @rhombus(#'symbol_stubs) section. It is kept as a plain
  number for sections of every type, although it is
  @rhombus(0) in typical sections other than stubs.
}

@doc(
  method (v :: ObjectVisitor).zerofill_section(
    segment :: Segment,
    segment_name :: Bytes || ReadableString,
    name :: Bytes || ReadableString,
    size :: Nat,
    ~type: type :: SectionType = #'zerofill,
    ~attributes: attributes :: Set.of(SectionAttribute) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: PosInt = 1
  )
){
  Visits a section that occupies @rhombus(size) bytes of
  zeros in memory, but no space in the file; @tt{__bss} is
  the most common example. The @rhombus(type) must be a
  zero-fill type: @rhombus(#'zerofill),
  @rhombus(#'gb_zerofill), or
  @rhombus(#'thread_local_zerofill). The other arguments are
  as for @rhombus(ObjectVisitor.section).
}

@//=============================================================================
@section(~tag: "macho-symbols"){Symbols}

The entries of the symbol table (@tt{nlist} or
@tt{nlist_64}) are visited in order.

@doc(
  method (v :: ObjectVisitor).symbol(
    name :: Bytes || ReadableString,
    ~section: section :: Any.of(#'undefined, #'absolute, #'prebound)
                           || Section || Alias = #'undefined,
    ~value: value :: Nat = 0,
    ~external: external :: Boolean = #false,
    ~private_external: private_external :: Boolean = #false,
    ~description: description :: Int.in(0, 0xFFFF) = 0
  )
){
  Visits an ordinary symbol, where the @rhombus(section)
  says where the symbol is defined:
  @itemlist(
    @item{a section, by what a method returned for it
    (@tt{N_SECT});},

    @item{@rhombus(#'undefined) (@tt{N_UNDF}), for a symbol
    that is not defined in the object (or is a common
    symbol);},

    @item{@rhombus(#'absolute) (@tt{N_ABS}), for a symbol
    whose value is not relative to any section;},

    @item{@rhombus(#'prebound) (@tt{N_PBUD}), for a
    prebound undefined symbol; or},

    @item{an @rhombus(Alias, ~class) (@tt{N_INDR}), for a
    symbol that is the same as the symbol named by the
    alias.})

  The symbol is visible to other objects iff
  @rhombus(external) is @rhombus(#true) (the @tt{N_EXT}
  bit). The @rhombus(private_external) corresponds to the
  @tt{N_PEXT} bit, which marks an external symbol as
  becoming local once linked. A common symbol is an
  undefined external symbol whose @rhombus(value) (its size)
  is nonzero.

  The @rhombus(value) must fit in the object's address size,
  and for a symbol that is defined in a section, it is the
  symbol's address (which includes the section's). It must
  be @rhombus(0) for an alias, whose target's name is stored
  in place of it. The @rhombus(description) is kept as a
  plain number (the @tt{n_desc} field), since its meaning
  depends on the kind of symbol; for instance, it holds
  flags such as @tt{N_WEAK_DEF} (@rhombus(0x80)) and
  @tt{N_NO_DEAD_STRIP} (@rhombus(0x20)), and the alignment
  of a common symbol.

  A symbol can be defined only in one of the first 255
  sections, since a symbol's section number has only 8 bits.
}

@doc(
  method (v :: ObjectVisitor).stab(
    name :: Bytes || ReadableString,
    type :: StabType,
    ~section_number: section_number :: Byte = 0,
    ~value: value :: Nat = 0,
    ~description: description :: Int.in(0, 0xFFFF) = 0
  )
){
  Visits a symbolic debugging entry (``stab''), which
  describes a source file, function, or the like to a
  debugger; linkers generate these from DWARF, so they
  rarely appear in relocatable objects.

  The @rhombus(section_number) is kept as a raw number (the
  @tt{n_sect} field), since its meaning depends on the
  @rhombus(type); when it refers to a section, it is the
  section's position among those of all segment commands,
  starting from @rhombus(1).
}

@doc(
  method (v :: ObjectVisitor).set_indirect_symbols(
    section :: Section,
    symbols :: List.of(
      Symbol || Any.of(#'local, #'absolute, #'local_absolute))
  )
){
  Visits the indirect symbols of a section whose type is
  @rhombus(#'non_lazy_symbol_pointers),
  @rhombus(#'lazy_symbol_pointers),
  @rhombus(#'lazy_dylib_symbol_pointers),
  @rhombus(#'thread_local_variable_pointers), or
  @rhombus(#'symbol_stubs). Such a section consists of
  entries that each correspond to a symbol, as recorded in
  the indirect symbol table. Each entry is the size of a
  pointer, except in a @rhombus(#'symbol_stubs) section,
  whose @rhombus(reserved2, ~datum) holds the size of each
  stub. There must be one of the @rhombus(symbols) for each
  entry. A section without any entries has none, and is not
  visited.

  Each of the @rhombus(symbols) is what a method returned
  for the symbol, or else says that the entry is for a local
  symbol (@tt{INDIRECT_SYMBOL_LOCAL}), an absolute symbol
  (@tt{INDIRECT_SYMBOL_ABS}), or a local absolute symbol
  (both), in which case the entry's contents are already
  final.
}

@//=============================================================================
@section(~tag: "macho-relocations"){Relocations}

@doc(
  method (v :: ObjectVisitor).relocations(section :: Section)
    :: maybe(RelocationVisitor)
){
  Starts to visit the relocations of a section that has any,
  which must be one with contents. The result is a visitor
  for them, or @rhombus(#false) to skip them.
}

@doc(
  class RelocationVisitor():
    nonfinal
  method (rv :: RelocationVisitor).finish()
){
  A @tech(~key: "Mach-O visitor"){visitor} for the
  relocations of a section, in order, whose
  @rhombus(RelocationVisitor.finish) method is called after
  the last of them.

  Each relocation is an instruction to adjust the section's
  contents at its @rhombus(offset, ~datum), in the manner
  specified by its processor-specific
  @rhombus(type, ~datum). The @rhombus(length, ~datum) is
  the base-2 logarithm of the size of the adjusted value (so
  that @rhombus(2) means 4 bytes, for instance), although
  some ARM relocations use it specially; the
  @rhombus(pc_relative, ~datum) determines whether the value
  is relative to the program counter.

  Some relocations (such as @tt{ARM64_RELOC_ADDEND},
  @tt{X86_64_RELOC_SUBTRACTOR}, and the various @tt{PAIR}
  types) modify the relocation that follows or precedes
  them; this library does not interpret such pairing, and
  leaves it to the order of the relocations.
}

@doc(
  method (rv :: RelocationVisitor).symbol_relocation(
    offset :: Nat,
    type :: Int.in(0, 15),
    length :: Int.in(0, 3),
    symbol :: Symbol,
    pc_relative :: Boolean = #false
  )
  method (rv :: RelocationVisitor).section_relocation(
    offset :: Nat,
    type :: Int.in(0, 15),
    length :: Int.in(0, 3),
    section :: Section,
    pc_relative :: Boolean = #false
  )
  method (rv :: RelocationVisitor).number_relocation(
    offset :: Nat,
    type :: Int.in(0, 15),
    length :: Int.in(0, 3),
    number :: Int.in(0, 0xFFFFFF),
    pc_relative :: Boolean = #false
  )
){
  Visits an ordinary relocation (a @tt{relocation_info}),
  which refers to a symbol (an ``external'' relocation), to
  a section, or to neither.

  In the last case, the @rhombus(number) (the
  @tt{r_symbolnum} field) can be @rhombus(0) for an absolute
  relocation, the addend of an @tt{ARM64_RELOC_ADDEND}
  relocation, or part of a value in a @tt{PAIR} relocation
  of an older architecture. When decoding, any relocation
  that is not external, and that is not of one of those
  types, refers to a section if its number is that of one.

  The @rhombus(offset) must fit in 31 bits (since the 32nd
  bit marks a scattered relocation), except in an object
  whose CPU type is @rhombus(#'x86_64), where it can use all
  32 bits.
}

@doc(
  method (rv :: RelocationVisitor).scattered_relocation(
    offset :: Nat,
    type :: Int.in(0, 15),
    length :: Int.in(0, 3),
    address :: Int.in(0, 0xFFFFFFFF),
    pc_relative :: Boolean = #false
  )
){
  Visits a scattered relocation (a
  @tt{scattered_relocation_info}), which refers to an
  @rhombus(address) rather than to a symbol or section.
  Scattered relocations appear in objects for 32-bit
  architectures, such as i386 and ARM; they cannot appear in
  an object whose CPU type is @rhombus(#'x86_64).

  The @rhombus(offset) must fit in 24 bits.
}
