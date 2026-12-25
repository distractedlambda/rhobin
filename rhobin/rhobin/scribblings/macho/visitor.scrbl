#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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
  A @tech(~key: "Mach-O visitor"){visitor} for an object.
  @secref("macho-visitors") describes what its methods have
  in common.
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

  @itemlist(
    @item{The @rhombus(cpu_type) is the CPU type
    (@tt{cputype}).},

    @item{The @rhombus(cls) says whether the object is a
    32-bit or a 64-bit one, and the @rhombus(byte_order)
    whether it is little-endian or big-endian. Together,
    they determine the file's encoding and magic number.},

    @item{The @rhombus(cpu_subtype) is a plain number
    (@tt{cpusubtype}), since its meaning depends on the
    @rhombus(cpu_type). It includes any capability bits in
    its high byte. The ``all'' subtype is @rhombus(0) for
    most CPU types, but @rhombus(3) for @rhombus(#'x86) and
    @rhombus(#'x86_64).},

    @item{The @rhombus(flags) are the header's flags
    (@tt{flags}). Typical objects have the
    @rhombus(#'subsections_via_symbols) flag, but a builder
    does @italic{not} add it automatically.})
}

@doc(
  method (v :: ObjectVisitor).finish()
){
  Visits the end of the object, after everything else. The
  result is also the result of @rhombus(decode).

  A builder writes the object when this is called, and
  returns @rhombus(#void).
}

@//=============================================================================
@section(~tag: "macho-commands"){Load Commands}

The @deftech{load commands} of an object are visited in the
order of the file. The sections of a segment command are a
part of it, and are visited after it and before the next
command (see @secref("macho-sections")).

@doc(
  method (v :: ObjectVisitor).segment(
    name :: Bytes || ReadableString = #"",
    ~max_protection: max_protection :: Int.in(0, 0xFFFFFFFF) = 7,
    ~initial_protection: initial_protection :: Int.in(0, 0xFFFFFFFF) = 7,
    ~flags: flags :: Int.in(0, 0xFFFFFFFF) = 0
  )
){
  Visits a segment command (@tt{LC_SEGMENT} in a 32-bit
  object, and @tt{LC_SEGMENT_64} in a 64-bit one).

  A relocatable object typically has a single segment, whose
  @rhombus(name) is empty, and whose protections are
  read-write-execute (@rhombus(7)). Each section then has
  the name of the segment that it belongs to once linked.

  The @rhombus(name) must fit in 16 bytes.

  The segment's address, size, and file range are not
  visited. A builder computes them to cover the addresses
  and file contents of the segment's sections.
}

@doc(
  method (v :: ObjectVisitor).symbol_table()
){
  Visits the command for the symbol table (@tt{LC_SYMTAB}),
  whose symbols are visited later (see
  @secref("macho-symbols")). An object has at most one.

  A builder supplies this command if it is needed but
  missing (see @secref("macho-builder-supplied")).
}

@doc(
  method (v :: ObjectVisitor).dynamic_symbol_table()
){
  Visits the command for the dynamic symbol table
  (@tt{LC_DYSYMTAB}). An object has at most one. In a
  relocatable object, this command records two things, which
  a builder computes:
  @itemlist(
    @item{the indirect symbol table (see
    @rhombus(ObjectVisitor.set_indirect_symbols)); and},

    @item{the ranges of the symbol table that hold local,
    defined, and undefined symbols, which must be in that
    order.})

  The kind of a symbol is one of these:
  @itemlist(
    @item{@bold{Local}, if it is a stab or is not
    external.},

    @item{@bold{Undefined}, if it is external, and its
    section is @rhombus(#'undefined) or
    @rhombus(#'prebound).},

    @item{@bold{Defined}, otherwise.})

  A symbol whose section is an @rhombus(Alias, ~class) can
  instead count as undefined, whether or not it is external,
  since it stands for a symbol defined elsewhere. Tools
  differ on this, so decoding accepts either choice. If the
  symbols are not already in order, a builder puts such a
  symbol among the undefined ones, as LLVM's assembler does.

  A builder supplies this command if it is needed but
  missing (see @secref("macho-builder-supplied")).
}

@doc(
  method (v :: ObjectVisitor).build_version(
    platform :: Platform,
    min_os :: Version,
    ~sdk: sdk :: Version = Version(0),
    ~tools: tools :: List.of(BuildTool) = []
  )
){
  Visits what the object was built for
  (@tt{LC_BUILD_VERSION}):
  @itemlist(
    @item{the @rhombus(platform), and its minimum OS version
    @rhombus(min_os);},

    @item{the version of the @rhombus(sdk), where
    @rhombus(Version(0)) means ``not applicable''; and},

    @item{the versions of any @rhombus(tools) that built
    it.})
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
  10.14).

  The @rhombus(platform) determines the command's type:
  @table(
    [@elem{Platform}, @elem{Command}],
    [@rhombus(#'macos), @tt{LC_VERSION_MIN_MACOSX}],
    [@rhombus(#'ios), @tt{LC_VERSION_MIN_IPHONEOS}],
    [@rhombus(#'tvos), @tt{LC_VERSION_MIN_TVOS}],
    [@rhombus(#'watchos), @tt{LC_VERSION_MIN_WATCHOS}],
  )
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
  raw bytes.

  The @rhombus(type) must be one whose command has this
  layout:
  @itemlist(
    @item{@rhombus(#'data_in_code) or
    @rhombus(#'linker_optimization_hint), which are the
    typical ones in relocatable objects; or},

    @item{@rhombus(#'atom_info), @rhombus(#'code_signature),
    @rhombus(#'dyld_chained_fixups),
    @rhombus(#'dyld_exports_trie),
    @rhombus(#'dylib_code_sign_drs),
    @rhombus(#'function_starts), or
    @rhombus(#'segment_split_info).})
}

@doc(
  method (v :: ObjectVisitor).raw_command(
    type :: CommandType,
    content :: Bytes
  )
){
  Visits any other command, such as one of type
  @rhombus(#'uuid). The @rhombus(content) is the raw bytes
  that follow its @tt{cmd} and @tt{cmdsize} fields.

  @itemlist(
    @item{The @rhombus(type) must not be that of a command
    that another method visits.},

    @item{The length of the @rhombus(content) must be a
    multiple of 4 in a 32-bit object, and of 8 in a 64-bit
    one, since the size of every load command is.})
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
  and which is part of the @rhombus(segment) command.

  @itemlist(
    @item{The @rhombus(segment_name) and @rhombus(name) are
    the names of the section's segment and of the section
    itself (such as @rhombus(#"__TEXT") and
    @rhombus(#"__text")). Each must fit in 16 bytes.},

    @item{The @rhombus(type) and @rhombus(attributes) are
    the low 8 bits and the high 24 bits of the section's
    flags. The @rhombus(type) must not be a
    @tech{zero-fill type} (see
    @rhombus(ObjectVisitor.zerofill_section)).},

    @item{The @rhombus(address) is the section's address.
    Unlike in typical ELF objects, sections in typical
    Mach-O objects have distinct addresses, which
    relocations against sections rely on.},

    @item{The @rhombus(alignment) must be a power of two
    that fits in the object's address size. It applies when
    the section is loaded, and also (up to the size of a
    pointer) to the placement of the section's contents
    within the file.},

    @item{The @rhombus(reserved2) is the size of each stub
    in a @rhombus(#'symbol_stubs) section, which must not be
    @rhombus(0) unless the section is empty. It is a plain
    number for sections of every type, although it is
    typically @rhombus(0) in others.},

    @item{The @rhombus(content) is raw bytes. The
    adjustments to make to it once linked are visited later,
    as relocations (see
    @rhombus(ObjectVisitor.relocations)).})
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
  zeros in memory, but no space in the file. The most common
  example is @tt{__bss}.

  The @rhombus(type) must be a @tech{zero-fill type}. The
  other arguments are as for
  @rhombus(ObjectVisitor.section).
}

@//=============================================================================
@section(~tag: "macho-symbols"){Symbols}

The entries of the symbol table (@tt{nlist} or
@tt{nlist_64}) are visited in order. Each is an ordinary
symbol or a stab.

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
  Visits an ordinary symbol.

  The @rhombus(section) says where the symbol is defined:
  @itemlist(
    @item{a section, by what a method returned for it
    (@tt{N_SECT}), which must be one of the first 255
    sections, since a symbol's section number has only 8
    bits;},

    @item{@rhombus(#'undefined) (@tt{N_UNDF}), for a symbol
    that is not defined in the object, or is a common
    symbol;},

    @item{@rhombus(#'absolute) (@tt{N_ABS}), for a symbol
    whose value is not relative to any section;},

    @item{@rhombus(#'prebound) (@tt{N_PBUD}), for a prebound
    undefined symbol; or},

    @item{an @rhombus(Alias, ~class) (@tt{N_INDR}), for a
    symbol that is the same as the one that the alias
    names.})

  The @rhombus(value) must fit in the object's address size.
  What it means depends on the symbol:
  @itemlist(
    @item{For a symbol that is defined in a section, it is
    the symbol's address, which includes the section's.},

    @item{For an alias, it must be @rhombus(0), since the
    target's name is stored in place of it.},

    @item{For an undefined external symbol, a nonzero value
    makes it a common symbol of that size.})

  The other arguments are:
  @itemlist(
    @item{@rhombus(external) (@tt{N_EXT}), which says
    whether the symbol is visible to other objects.},

    @item{@rhombus(private_external) (@tt{N_PEXT}), which
    marks an external symbol as becoming local once
    linked.},

    @item{@rhombus(description) (@tt{n_desc}), which is a
    plain number, since its meaning depends on the kind of
    symbol. For instance, it holds flags such as
    @tt{N_WEAK_DEF} (@rhombus(0x80)) and
    @tt{N_NO_DEAD_STRIP} (@rhombus(0x20)), and the alignment
    of a common symbol.})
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
  debugger. Linkers generate these from DWARF, so they
  rarely appear in relocatable objects.

  The @rhombus(section_number) is a plain number
  (@tt{n_sect}), since its meaning depends on the
  @rhombus(type). When it refers to a section, it is the
  section's position among those of all segment commands,
  from @rhombus(1).

  The @rhombus(value) must fit in the object's address size.
}

@doc(
  method (v :: ObjectVisitor).set_indirect_symbols(
    section :: Section,
    symbols :: List.of(
      Symbol || Any.of(#'local, #'absolute, #'local_absolute))
  )
){
  Visits the indirect symbols of a section that consists of
  symbol pointers or stubs. Each entry of such a section
  corresponds to a symbol, which the indirect symbol table
  records.

  The type of the section determines the size of an entry:
  @table(
    [@elem{Section type}, @elem{Entry size}],
    [@rhombus(#'non_lazy_symbol_pointers), @elem{the size of a pointer}],
    [@rhombus(#'lazy_symbol_pointers), @elem{the size of a pointer}],
    [@rhombus(#'lazy_dylib_symbol_pointers), @elem{the size of a pointer}],
    [@rhombus(#'thread_local_variable_pointers), @elem{the size of a pointer}],
    [@rhombus(#'symbol_stubs), @elem{the section's @rhombus(~reserved2)}],
  )

  There must be one of the @rhombus(symbols) for each entry.
  A section without any entries has none, and is not
  visited. Sections of other types cannot have any.

  Each of the @rhombus(symbols) is one of the following. If
  it is not a symbol, the entry's contents are already
  final.
  @itemlist(
    @item{a symbol, by what a method returned for it;},

    @item{@rhombus(#'local) (@tt{INDIRECT_SYMBOL_LOCAL}),
    for a local symbol;},

    @item{@rhombus(#'absolute) (@tt{INDIRECT_SYMBOL_ABS}),
    for an absolute symbol; or},

    @item{@rhombus(#'local_absolute) (both), for a local
    absolute symbol.})
}

@//=============================================================================
@section(~tag: "macho-relocations"){Relocations}

@doc(
  method (v :: ObjectVisitor).relocations(section :: Section)
    :: maybe(RelocationVisitor)
){
  Starts to visit the relocations of the @rhombus(section),
  which has at least one when @rhombus(decode) calls this.
  The result is a visitor for them, or @rhombus(#false) to
  skip them.

  The @rhombus(section) must not be a zero-fill one, which
  has no contents to adjust. A builder can be asked for the
  relocations of the same section several times, and adds to
  those that it already has.
}

@doc(
  class RelocationVisitor():
    nonfinal
){
  A @tech(~key: "Mach-O visitor"){visitor} for the
  relocations of a section, in order.

  Each relocation is an instruction to adjust the section's
  contents. The methods that visit one have these arguments
  in common:
  @itemlist(
    @item{@rhombus(offset, ~datum) is where in the section's
    contents to make the adjustment. It must fit in 31 bits,
    except where noted otherwise.},

    @item{@rhombus(type, ~datum) says how to make it, and is
    specific to the CPU type.},

    @item{@rhombus(length, ~datum) is the base-2 logarithm
    of the size of the adjusted value, so @rhombus(2) means
    4 bytes, for instance. Some ARM relocations use it
    differently.},

    @item{@rhombus(pc_relative, ~datum) says whether the
    value is relative to the program counter.})

  Some relocations modify the one that follows or precedes
  them, such as @tt{ARM64_RELOC_ADDEND},
  @tt{X86_64_RELOC_SUBTRACTOR}, and the various @tt{PAIR}
  types. This library does not interpret such pairing, and
  leaves it to the order of the relocations.
}

@doc(
  method (rv :: RelocationVisitor).finish()
){
  Visits the end of the section's relocations, after the
  last of them.
}

@doc(
  method (rv :: RelocationVisitor).symbol_relocation(
    offset :: Nat,
    type :: Int.in(0, 15),
    length :: Int.in(0, 3),
    symbol :: Symbol,
    pc_relative :: Boolean = #false
  )
){
  Visits a relocation that refers to a @rhombus(symbol) (an
  ``external'' @tt{relocation_info}).

  If the object's CPU type is @rhombus(#'x86_64), the
  @rhombus(offset) can use all 32 bits. In others, the
  highest bit marks a scattered relocation.
}

@doc(
  method (rv :: RelocationVisitor).section_relocation(
    offset :: Nat,
    type :: Int.in(0, 15),
    length :: Int.in(0, 3),
    section :: Section,
    pc_relative :: Boolean = #false
  )
){
  Visits a relocation that refers to a @rhombus(section) (a
  @tt{relocation_info} that is not ``external'').

  The @rhombus(offset) is as for
  @rhombus(RelocationVisitor.symbol_relocation).
}

@doc(
  method (rv :: RelocationVisitor).number_relocation(
    offset :: Nat,
    type :: Int.in(0, 15),
    length :: Int.in(0, 3),
    number :: Int.in(0, 0xFFFFFF),
    pc_relative :: Boolean = #false
  )
){
  Visits a relocation that refers to neither a symbol nor a
  section, but has a @rhombus(number) in place of one (the
  @tt{r_symbolnum} of a @tt{relocation_info} that is not
  ``external''). The @rhombus(number) can be
  @itemlist(
    @item{the addend of an @tt{ARM64_RELOC_ADDEND}
    relocation;},

    @item{part of a value, in a @tt{PAIR} relocation of an
    older architecture; or},

    @item{@rhombus(0), for an absolute relocation.})

  When decoding, a relocation that is not of one of the
  first two kinds refers to a section instead (see
  @rhombus(RelocationVisitor.section_relocation)) if its
  number is that of one.

  The @rhombus(offset) is as for
  @rhombus(RelocationVisitor.symbol_relocation).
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
  @rhombus(address) rather than to a symbol or section. The
  @rhombus(offset) must fit in 24 bits.

  Scattered relocations appear in objects for 32-bit
  architectures, such as i386 and ARM. In a file, the
  highest bit of @tt{r_address} marks them, except in an
  object whose CPU type is @rhombus(#'x86_64), which cannot
  have any. There, the bit is part of the offset of another
  relocation.
}
