#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhombus open
      rhobin/macho)

@(def macho_eval = make_rhombus_eval())

@examples(
  ~eval: macho_eval
  ~hidden:
    import rhobin/macho
)

@title(~tag: "macho"){Mach-O Object Files}

@docmodule(rhobin/macho)

The @rhombusmodname(rhobin/macho) library reads and writes
Mach-O relocatable object files (that is, the @filepath{.o}
files produced by compilers and assemblers for Apple
platforms), representing each as an immutable
@rhombus(macho.Object, ~class).

An object is little more than a list of @tech{load
commands}, plus a few header fields. The library interprets
the commands that tie an object together (segments and
their sections, the symbol tables, and relocations), along
with those that record build information and linker
options; it keeps the contents of all other commands, and of
all sections, as raw bytes. Any part of an object can
therefore be inspected or replaced, and objects can be built
from scratch.

@local_table_of_contents()

@//=============================================================================
@section(~tag: "macho-model"){Representation}

Some Mach-O structures refer to others by number. Within
this library, a reference to a section is an index into
@rhombus(macho.Object.sections), which lists the sections of
all segment commands in order, and a reference to a symbol
is an index into @rhombus(macho.Object.symbols). Mach-O
itself numbers sections from @rhombus(1) (since
@rhombus(0) means ``no section''), so a section's Mach-O
@deftech{ordinal} is one @italic{more} than its index; the
section at index @rhombus(0), for instance, has ordinal
@rhombus(1). Symbols, in contrast, are numbered from
@rhombus(0) in Mach-O as well, so their indices need no
adjustment. A few fields whose meaning depends on context
(such as a non-external relocation's
@rhombus(macho.Relocation.symbol_number)) are kept as raw
numbers, and so hold ordinals rather than indices.

The string table is not stored directly. Instead, names are
stored in the symbols that have them, and the string table's
contents are synthesized during encoding.
Similarly, fields that follow from other information (such
as file offsets, sizes, counts, the extent of each segment,
the ranges of the dynamic symbol table, and each section's
index into the indirect symbol table) are computed during
encoding.

Names (of symbols, sections, and segments) and linker
options are byte strings rather than strings, since Mach-O
gives them no particular encoding (in particular, it does
not require them to be UTF-8); each is therefore always an
@rhombus(ImmutableBytes, ~annot), which decoding reproduces
exactly. For convenience, however, a field written below as
@rhombus(Bytes || ReadableString, ~annot) also accepts a
mutable byte string (which is copied) or a string (which is
encoded as UTF-8), and converts it to an
@rhombus(ImmutableBytes, ~annot). Similarly, the contents of
sections and commands are always an
@rhombus(ImmutableBytes, ~annot), but a mutable byte string
is accepted (and copied) in their place.

Many Mach-O fields hold values from an open-ended set of
constants. Each such field has an enumeration annotation
(e.g. @rhombus(macho.CpuType, ~annot)) that names common
values as symbols, but that is also satisfied by any number
which fits the field. Decoding produces a symbol whenever
one is defined, and a number otherwise; encoding treats a
number that has a symbol just like that symbol.

Decoding and then re-encoding an object preserves
everything this library represents, which includes all
section contents, but @italic{not} necessarily the original
file layout: offsets and padding may change, as may the
order of strings within the string table. (For objects
produced by LLVM, however, re-encoding typically reproduces
the original file exactly.) Conversely, decoding an encoded
object always produces an equal
@rhombus(macho.Object, ~class) (as long as the original has
no numbers in place of the symbols defined for them), and
encoding is deterministic.

The following are not currently supported:
@itemlist(
  @item{Files other than relocatable objects (such as
  executables, dynamic libraries, and universal binaries).},

  @item{The dynamic symbol table's table of contents, module
  table, external reference table, and external and local
  relocation tables, all of which are empty in relocatable
  objects; decoding an object in which any of them is
  nonempty fails with an error.},

  @item{A segment's address, size, and file range, which are
  computed during encoding, and the @tt{reserved1} field of
  sections whose type does not use the indirect symbol
  table, as well as the @tt{reserved2} field of zero-fill
  sections and the @tt{reserved3} field of 64-bit sections;
  these are dropped when decoding.},

  @item{Load commands, other than those interpreted by this
  library, that refer to other parts of the file (such as
  @tt{LC_NOTE}); since their contents are kept as raw bytes,
  their offsets are not adjusted when the file's layout
  changes.})

@//=============================================================================
@section(~tag: "macho-object"){Objects}

@doc(
  class macho.Object(
    ~cls: cls :: macho.Class = #'macho64,
    ~byte_order: byte_order :: macho.ByteOrder = #'little,
    ~cpu_type: cpu_type :: macho.CpuType,
    ~cpu_subtype: cpu_subtype :: Int.in(0, 0xFFFFFFFF) = 0,
    ~flags: flags :: Set.of(macho.HeaderFlag) = Set{},
    ~commands: commands :: List.of(macho.Command) = [],
  )
){
  Represents a Mach-O relocatable object file.

  The @rhombus(cls) and @rhombus(byte_order) determine the
  file's encoding (32-bit or 64-bit, and little-endian or
  big-endian, respectively), and therefore its magic
  number. The @rhombus(cpu_type), @rhombus(cpu_subtype), and
  @rhombus(flags) correspond directly to the Mach-O header's
  @tt{cputype}, @tt{cpusubtype}, and @tt{flags} fields; the
  @rhombus(cpu_subtype) is kept as a plain number, since its
  meaning depends on the @rhombus(cpu_type), and it includes
  any capability bits in its high byte. Typical objects
  have the @rhombus(#'subsections_via_symbols) flag, but it
  is @italic{not} added automatically.

  @margin_note{The ``all'' subtype is @rhombus(0) for most
  CPU types, but @rhombus(3) for @rhombus(#'x86) and
  @rhombus(#'x86_64).}

  Cross-references among sections and symbols are not
  checked when an object is constructed, but only once it is
  encoded.

  @examples(
    ~eval: macho_eval
    ~defn:
      def obj:
        macho.Object(
          ~cpu_type: #'arm64,
          ~flags: {#'subsections_via_symbols},
          ~commands: [
            macho.SegmentCommand(
              ~sections: [
                macho.ContentSection(
                  ~segment: "__TEXT",
                  ~name: "__text",
                  ~attributes: {
                    #'pure_instructions, #'some_instructions},
                  ~alignment: 4,
                  // mov w0, #42; ret
                  ~content: #"\x40\x05\x80\x52\xC0\x03\x5F\xD6")]),
            macho.BuildVersionCommand(
              ~platform: #'macos,
              ~min_os: macho.Version(13)),
            macho.SymbolTableCommand(
              ~symbols: [
                macho.Symbol(
                  ~name: "_answer",
                  ~section: 0,
                  ~external: #true)]),
            macho.DynamicSymbolTableCommand()])
    ~repl:
      def bstr = obj.to_bytes()
      bstr.length()
      macho.Object.from_bytes(bstr) == obj
      def obj32 = obj with (cls = #'macho32, cpu_type = #'arm64_32)
      obj32.to_bytes().length()
  )
}

@doc(
  fun macho.Object.read(in :: Port.Input = Port.Input.current())
    :: macho.Object
  fun macho.Object.from_bytes(bstr :: Bytes) :: macho.Object
){
  Decodes an object file, either reading it from
  @rhombus(in) (until an end-of-file) or taking it from
  @rhombus(bstr).

  Decoding fails with an error if the input is not a
  well-formed Mach-O relocatable object file, including when
  a load command's size is wrong for its type, when a
  reference to a section, symbol, or string is out of range,
  or when the dynamic symbol table's ranges do not match the
  symbols' kinds (as described for
  @rhombus(macho.DynamicSymbolTableCommand, ~class)).

  In an object whose @rhombus(macho.Object.cpu_type) is
  anything other than @rhombus(#'x86_64), a relocation whose
  @tt{r_address} has its high bit set is decoded as a
  @rhombus(macho.ScatteredRelocation, ~class); x86-64 has no
  scattered relocations, so the bit is instead part of the
  relocation's offset.

  @rhombusblock(
    def obj:
      Port.Input.using ~file "hello.o":
        macho.Object.read()
    for (sec in obj.sections):
      println(sec.segment, ",", sec.name, " ", sec.section_type)
  )
}

@doc(
  method (obj :: macho.Object).write(out :: Port.Output = Port.Output.current())
    :: Void
  method (obj :: macho.Object).to_bytes() :: Bytes
){
  Encodes @rhombus(obj) as an object file, either writing it
  to @rhombus(out) or returning it as a byte string.

  Encoding lays out the Mach-O header and load commands,
  followed by the contents of each section in order (aligned
  as specified, up to the size of a pointer), followed by
  the relocations of each section, the data of each
  @rhombus(macho.LinkEditDataCommand, ~class), the indirect
  symbol table, the symbol table, and the string table.

  Encoding fails with an error if @rhombus(obj) is
  inconsistent, such as when a reference to a section or
  symbol is out of range, when a value does not fit in its
  field (which may depend on @rhombus(macho.Object.cls)),
  when a name contains a NUL character, when a section or
  segment name is longer than 16 bytes, when there is more
  than one @rhombus(macho.SymbolTableCommand, ~class) or
  @rhombus(macho.DynamicSymbolTableCommand, ~class), or when
  a section's indirect symbols do not match its type and
  contents.
}

@doc(
  property (obj :: macho.Object).sections :: List.of(macho.Section)
  property (obj :: macho.Object).symbols :: List.of(macho.SymbolEntry)
){
  The sections of all of @rhombus(obj)'s
  @rhombus(macho.SegmentCommand, ~class)s, in order, and the
  symbols of its @rhombus(macho.SymbolTableCommand, ~class)
  (or @rhombus([]) if it has none), respectively. Section
  and symbol references are indices into these lists.
}

@//=============================================================================
@section(~tag: "macho-commands"){Load Commands}

@doc(
  class macho.Command():
    nonfinal
){
  A @deftech{load command}. This class is abstract, with
  each kind of command represented by a subclass; the
  commands of an object appear in
  @rhombus(macho.Object.commands) in the order that they
  appear in the file.
}

@doc(
  class macho.SegmentCommand(
    ~name: name :: Bytes || ReadableString = #"",
    ~sections: sections :: List.of(macho.Section) = [],
    ~max_protection: max_protection :: Int.in(0, 0xFFFFFFFF) = 7,
    ~initial_protection: initial_protection :: Int.in(0, 0xFFFFFFFF) = 7,
    ~flags: flags :: Int.in(0, 0xFFFFFFFF) = 0,
  ):
    extends macho.Command
){
  A segment (@tt{LC_SEGMENT} or @tt{LC_SEGMENT_64},
  depending on @rhombus(macho.Object.cls)), which holds
  @rhombus(sections).

  A relocatable object typically has a single segment, whose
  @rhombus(name) is @rhombus("") and whose protections are
  read-write-execute (@rhombus(7)); each section then
  records the name of the segment that it belongs to once
  linked (see @rhombus(macho.Section.segment)). The
  segment's address, size, and file range are computed
  during encoding, to cover the addresses and file contents
  of its sections.
}

@doc(
  class macho.SymbolTableCommand(
    ~symbols: symbols :: List.of(macho.SymbolEntry) = [],
  ):
    extends macho.Command
){
  The symbol table (@tt{LC_SYMTAB}), along with its string
  table, whose contents are synthesized during encoding from
  the names of the @rhombus(symbols) (and of their
  @rhombus(macho.Alias, ~class) targets). Each distinct name
  is stored only once, and a name that is a suffix of
  another shares its storage.

  An object has at most one symbol table.
}

@doc(
  class macho.DynamicSymbolTableCommand():
    extends macho.Command
){
  The dynamic symbol table (@tt{LC_DYSYMTAB}), whose
  contents are synthesized during encoding; an object has at
  most one. In a relocatable object, this command records
  two things: the ranges of the symbol table that hold local
  symbols, defined external symbols, and undefined external
  symbols, and the indirect symbol table (see
  @rhombus(macho.ContentSection.indirect_symbols)).

  More specifically, a symbol is @italic{local} if it is a
  @rhombus(macho.Stab, ~class) or if its
  @rhombus(macho.Symbol.external) is @rhombus(#false); it is
  @italic{undefined} if it is external and its
  @rhombus(macho.Symbol.section) is @rhombus(#'undefined) or
  @rhombus(#'prebound); and it is @italic{defined}
  otherwise. When an object has a dynamic symbol table, all
  local symbols must precede all defined symbols, which must
  precede all undefined symbols.

  A symbol whose @rhombus(macho.Symbol.section) is an
  @rhombus(macho.Alias, ~class) can instead count as
  undefined, whether or not it is external, since it stands
  for a symbol defined elsewhere. Encoding counts such a
  symbol as undefined if only undefined symbols and other
  aliases follow it, as LLVM's assembler does; decoding
  accepts either choice, since tools differ.
}

@doc(
  class macho.BuildVersionCommand(
    ~platform: platform :: macho.Platform,
    ~min_os: min_os :: macho.Version,
    ~sdk: sdk :: macho.Version = macho.Version(0),
    ~tools: tools :: List.of(macho.BuildTool) = [],
  ):
    extends macho.Command
  class macho.BuildTool(
    ~tool: tool :: macho.Tool,
    ~version: version :: macho.Version,
  )
){
  The platform and minimum OS version that an object was
  built for (@tt{LC_BUILD_VERSION}), along with the SDK
  version (where @rhombus(macho.Version(0)) means ``not
  applicable''), and the versions of any @rhombus(tools)
  that built it.
}

@doc(
  class macho.VersionMinCommand(
    ~platform: platform :: macho.VersionMinPlatform,
    ~min_os: min_os :: macho.Version,
    ~sdk: sdk :: macho.Version = macho.Version(0),
  ):
    extends macho.Command
  enum macho.VersionMinPlatform
  | macos
  | ios
  | tvos
  | watchos
){
  The older form of
  @rhombus(macho.BuildVersionCommand, ~class), which is used
  for OS versions that predate it (such as macOS versions
  before 10.14). The @rhombus(platform) determines the
  command's type: @tt{LC_VERSION_MIN_MACOSX},
  @tt{LC_VERSION_MIN_IPHONEOS}, @tt{LC_VERSION_MIN_TVOS}, or
  @tt{LC_VERSION_MIN_WATCHOS}.
}

@doc(
  class macho.Version(
    major :: Int.in(0, 0xFFFF),
    minor :: Byte = 0,
    patch :: Byte = 0,
  )
){
  A version number, which Mach-O packs into 32 bits.
}

@doc(
  class macho.LinkerOptionCommand(
    ~options: options :: List.of(Bytes || ReadableString) = [],
  ):
    extends macho.Command
){
  Command-line options for a linker (@tt{LC_LINKER_OPTION}),
  such as @rhombus([#"-framework", #"Foundation"]), which
  compilers emit for autolinking.
}

@doc(
  class macho.LinkEditDataCommand(
    ~type: type :: macho.CommandType,
    ~content: content :: Bytes = #"",
  ):
    extends macho.Command
){
  A command that refers to data elsewhere in the file (a
  @tt{linkedit_data_command}), which is kept as raw bytes in
  @rhombus(content). In relocatable objects, the typical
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
  class macho.RawCommand(
    ~type: type :: macho.CommandType,
    ~content: content :: Bytes = #"",
  ):
    extends macho.Command
){
  A command whose contents (the bytes that follow its
  @tt{cmd} and @tt{cmdsize} fields) are kept as raw bytes.
  This covers any command type that this library does not
  otherwise interpret, such as @rhombus(#'uuid).

  The @rhombus(type) must not be one that decoding would
  interpret (i.e., one represented by another subclass of
  @rhombus(macho.Command, ~class)), and the length of
  @rhombus(content) must be a multiple of 4 in a 32-bit
  object, and of 8 in a 64-bit object, since the size of
  every load command is.
}

@//=============================================================================
@section(~tag: "macho-sections"){Sections}

@doc(
  class macho.Section(
    ~segment: segment :: Bytes || ReadableString = #"",
    ~name: name :: Bytes || ReadableString = #"",
    ~attributes: attributes :: Set.of(macho.SectionAttribute) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: PosInt = 1,
  ):
    nonfinal
  property (sec :: macho.Section).section_type :: macho.SectionType
){
  A @deftech(~key: "Mach-O section"){section} of an object
  file. This class is abstract, with sections that occupy
  space in the file represented by
  @rhombus(macho.ContentSection, ~class), and sections that
  do not represented by
  @rhombus(macho.ZeroFillSection, ~class).

  The @rhombus(segment) and @rhombus(name) are the names of
  the section's segment and of the section itself (such as
  @rhombus(#"__TEXT") and @rhombus(#"__text")), each of
  which must fit in 16 bytes. The
  @rhombus(attributes) are the high 24 bits of the section's
  flags, and the @rhombus(address) is its address; unlike in
  typical ELF objects, sections in typical Mach-O objects
  have distinct addresses, which non-external relocations
  rely on. The @rhombus(alignment) is the section's required
  alignment, and must be a power of two that fits in the
  object's address size; it applies both when the section
  is loaded and (up to the size of a pointer) to the
  placement of the section's contents within the file.

  The @rhombus(macho.Section.section_type) property reports
  the section's type (the low 8 bits of its flags).
}

@doc(
  class macho.ContentSection(
    ~type: type :: macho.SectionType = #'regular,
    ~content: content :: Bytes = #"",
    ~relocations: relocations :: List.of(macho.RelocationEntry) = [],
    ~indirect_symbols: indirect_symbols :: List.of(macho.IndirectSymbol) = [],
    ~reserved2: reserved2 :: Int.in(0, 0xFFFFFFFF) = 0,
  ):
    extends macho.Section
){
  A section whose contents occupy space in the file, which
  covers every section whose @rhombus(type) is not a
  zero-fill type (i.e., not @rhombus(#'zerofill),
  @rhombus(#'gb_zerofill), or
  @rhombus(#'thread_local_zerofill)). The section's
  @rhombus(content) is kept as raw bytes, and its
  @rhombus(relocations) are the adjustments to make to the
  @rhombus(content) once linked.

  Sections whose @rhombus(type) is
  @rhombus(#'non_lazy_symbol_pointers),
  @rhombus(#'lazy_symbol_pointers),
  @rhombus(#'lazy_dylib_symbol_pointers),
  @rhombus(#'thread_local_variable_pointers), or
  @rhombus(#'symbol_stubs) consist of entries that each
  correspond to a symbol, as recorded in the indirect symbol
  table; @rhombus(indirect_symbols) lists those symbols, in
  order, and must be empty for all other types. Each entry
  is the size of a pointer, except in a
  @rhombus(#'symbol_stubs) section, whose
  @rhombus(reserved2) holds the size of each stub. The
  length of @rhombus(content) must be the number of
  @rhombus(indirect_symbols) times the size of an entry;
  moreover, an object with indirect symbols must have a
  @rhombus(macho.DynamicSymbolTableCommand, ~class), which
  holds the indirect symbol table.

  The @rhombus(reserved2) is kept as a plain number for
  sections of every type, although it is @rhombus(0) in
  typical sections other than stubs.
}

@doc(
  class macho.ZeroFillSection(
    ~type: type :: macho.SectionType = #'zerofill,
    ~size: size :: Nat = 0,
  ):
    extends macho.Section
){
  A section that occupies @rhombus(size) bytes of zeros in
  memory, but no space in the file; @tt{__bss} is the most
  common example. The @rhombus(type) must be a zero-fill
  type: @rhombus(#'zerofill), @rhombus(#'gb_zerofill), or
  @rhombus(#'thread_local_zerofill).
}

@doc(
  enum macho.IndirectSymbol
  | local
  | absolute
  | local_absolute
  | ~is_a Nat
){
  An entry in the indirect symbol table, which refers either
  to a symbol (by index) or else to a local symbol
  (@tt{INDIRECT_SYMBOL_LOCAL}), an absolute symbol
  (@tt{INDIRECT_SYMBOL_ABS}), or a local absolute symbol
  (both), in which case the entry's contents are already
  final.
}

@//=============================================================================
@section(~tag: "macho-symbols"){Symbols and Relocations}

@doc(
  class macho.SymbolEntry(
    ~name: name :: Bytes || ReadableString = #"",
    ~description: description :: Int.in(0, 0xFFFF) = 0,
    ~value: value :: Nat = 0,
  ):
    nonfinal
){
  An entry of a symbol table (an @tt{nlist} or
  @tt{nlist_64}). This class is abstract, with ordinary
  symbols represented by @rhombus(macho.Symbol, ~class),
  and symbolic debugging entries represented by
  @rhombus(macho.Stab, ~class).

  The @rhombus(description) is kept as a plain number (the
  @tt{n_desc} field), since its meaning depends on the kind
  of symbol; for instance, it holds flags such as
  @tt{N_WEAK_DEF} (@rhombus(0x80)) and
  @tt{N_NO_DEAD_STRIP} (@rhombus(0x20)), and the alignment
  of a common symbol. The @rhombus(value) must fit in the
  object's address size.
}

@doc(
  class macho.Symbol(
    ~section: section :: macho.SymbolSection = #'undefined,
    ~external: external :: Boolean = #false,
    ~private_external: private_external :: Boolean = #false,
  ):
    extends macho.SymbolEntry
){
  An ordinary symbol, which @rhombus(section) describes the
  definition of, and which is visible to other objects iff
  @rhombus(external) is @rhombus(#true) (the @tt{N_EXT}
  bit). The @rhombus(private_external) corresponds to the
  @tt{N_PEXT} bit, which marks an external symbol as
  becoming local once linked.

  A common symbol is represented as an undefined external
  symbol whose @rhombus(macho.SymbolEntry.value) (its size)
  is nonzero.
}

@doc(
  enum macho.SymbolSection
  | undefined
  | absolute
  | prebound
  | ~is_a Nat
  | ~is_a macho.Alias
  class macho.Alias(name :: Bytes || ReadableString)
){
  Where a symbol is defined, which is one of the following:
  @itemlist(
    @item{a section, referred to by index (@tt{N_SECT});},

    @item{@rhombus(#'undefined) (@tt{N_UNDF}), for a symbol
    that is not defined in the object (or is a common
    symbol);},

    @item{@rhombus(#'absolute) (@tt{N_ABS}), for a symbol
    whose value is not relative to any section;},

    @item{@rhombus(#'prebound) (@tt{N_PBUD}), for a
    prebound undefined symbol; or},

    @item{an @rhombus(macho.Alias, ~class) (@tt{N_INDR}),
    for a symbol that is the same as the symbol named by
    the alias's @rhombus(name).})

  A symbol defined in a section must refer to one of the
  first 255 sections, since a symbol's section ordinal has
  only 8 bits. An alias's name is stored in place of a
  symbol's value, so the @rhombus(macho.SymbolEntry.value)
  of a symbol whose @rhombus(macho.Symbol.section) is an
  @rhombus(macho.Alias, ~class) must be @rhombus(0).
}

@doc(
  class macho.Stab(
    ~type: type :: macho.StabType,
    ~section_number: section_number :: Byte = 0,
  ):
    extends macho.SymbolEntry
){
  A symbolic debugging entry (``stab''), which describes a
  source file, function, or the like to a debugger; linkers
  generate these from DWARF, so they rarely appear in
  relocatable objects. The @rhombus(section_number) is kept
  as a raw number (the @tt{n_sect} field), since its meaning
  depends on the @rhombus(type); when it refers to a
  section, it holds the section's @tech{ordinal}.
}

@doc(
  class macho.RelocationEntry(
    ~offset: offset :: Nat,
    ~type: type :: Int.in(0, 15),
    ~length: length :: Int.in(0, 3),
    ~pc_relative: pc_relative :: Boolean = #false,
  ):
    nonfinal
){
  An entry of a section's relocation table. This class is
  abstract, with ordinary relocations represented by
  @rhombus(macho.Relocation, ~class), and scattered
  relocations represented by
  @rhombus(macho.ScatteredRelocation, ~class).

  Each relocation is an instruction to adjust the section's
  contents at @rhombus(offset), in the manner specified by
  the processor-specific @rhombus(type). The
  @rhombus(length) is the base-2 logarithm of the size of
  the adjusted value (so that @rhombus(2) means 4 bytes, for
  instance), although some ARM relocations use it
  specially; the @rhombus(pc_relative) determines whether
  the value is relative to the program counter.

  Some relocations (such as @tt{ARM64_RELOC_ADDEND},
  @tt{X86_64_RELOC_SUBTRACTOR}, and the various @tt{PAIR}
  types) modify the relocation that follows or precedes
  them; this library does not interpret such pairing, and
  leaves it to the order of
  @rhombus(macho.ContentSection.relocations).
}

@doc(
  class macho.Relocation(
    ~extern: extern :: Boolean = #false,
    ~symbol_number: symbol_number :: Int.in(0, 0xFFFFFF) = 0,
  ):
    extends macho.RelocationEntry
){
  An ordinary relocation (a @tt{relocation_info}).

  When @rhombus(extern) is @rhombus(#true), the
  @rhombus(symbol_number) refers to a symbol (by index).
  Otherwise, the @rhombus(symbol_number) is kept as a raw
  number, since its meaning depends on the
  @rhombus(macho.RelocationEntry.type); usually, it holds
  the @tech{ordinal} of the section whose address the
  relocation is relative to (or @rhombus(0) for an absolute
  relocation), but it holds an addend in an
  @tt{ARM64_RELOC_ADDEND} relocation, for instance.

  The @rhombus(macho.RelocationEntry.offset) must fit in 31
  bits (since the 32nd bit marks a scattered relocation),
  except in an object whose
  @rhombus(macho.Object.cpu_type) is @rhombus(#'x86_64),
  where it can use all 32 bits.
}

@doc(
  class macho.ScatteredRelocation(
    ~value: value :: Int.in(0, 0xFFFFFFFF) = 0,
  ):
    extends macho.RelocationEntry
){
  A scattered relocation (a
  @tt{scattered_relocation_info}), which refers to an
  address (the @rhombus(value)) rather than to a symbol or
  section. Scattered relocations appear in objects for
  32-bit architectures, such as i386 and ARM; they cannot
  appear in an object whose
  @rhombus(macho.Object.cpu_type) is @rhombus(#'x86_64).

  The @rhombus(macho.RelocationEntry.offset) of a scattered
  relocation must fit in 24 bits.
}

@//=============================================================================
@section(~tag: "macho-enums"){Enumerations}

@doc(
  enum macho.Class
  | macho32
  | macho64
  enum macho.ByteOrder
  | little
  | big
){
  An object's word size (determining whether its magic
  number is @tt{MH_MAGIC} or @tt{MH_MAGIC_64}) and byte
  order, respectively.
}

@doc(
  enum macho.CpuType
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | vax
  | mc680x0
  | x86
  | x86_64
  | mc98000
  | hppa
  | arm
  | arm64
  | arm64_32
  | mc88000
  | sparc
  | i860
  | powerpc
  | powerpc64
  | riscv
){
  A CPU type (@tt{cputype}), where each enumerated symbol
  corresponds to the @tt{CPU_TYPE_} constant of the same
  name (in uppercase).
}

@doc(
  enum macho.HeaderFlag
  | ~is_a PosInt
  | noundefs
  | incrlink
  | dyldlink
  | bindatload
  | prebound
  | split_segs
  | lazy_init
  | twolevel
  | force_flat
  | nomultidefs
  | nofixprebinding
  | prebindable
  | allmodsbound
  | subsections_via_symbols
  | canonical
  | weak_defines
  | binds_to_weak
  | allow_stack_execution
  | root_safe
  | setuid_safe
  | no_reexported_dylibs
  | pie
  | dead_strippable_dylib
  | has_tlv_descriptors
  | no_heap_execution
  | app_extension_safe
  | nlist_outofsync_with_dyldinfo
  | sim_support
  | dylib_in_cache
){
  A header flag, as found in @rhombus(macho.Object.flags),
  where each enumerated symbol corresponds to the @tt{MH_}
  constant of the same name (in uppercase). Other flags are
  represented as numbers with exactly one bit set.
}

@doc(
  enum macho.CommandType
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | segment
  | symtab
  | symseg
  | thread
  | unixthread
  | loadfvmlib
  | idfvmlib
  | ident
  | fvmfile
  | prepage
  | dysymtab
  | load_dylib
  | id_dylib
  | load_dylinker
  | id_dylinker
  | prebound_dylib
  | routines
  | sub_framework
  | sub_umbrella
  | sub_client
  | sub_library
  | twolevel_hints
  | prebind_cksum
  | load_weak_dylib
  | segment_64
  | routines_64
  | uuid
  | rpath
  | code_signature
  | segment_split_info
  | reexport_dylib
  | lazy_load_dylib
  | encryption_info
  | dyld_info
  | dyld_info_only
  | load_upward_dylib
  | version_min_macosx
  | version_min_iphoneos
  | function_starts
  | dyld_environment
  | main
  | data_in_code
  | source_version
  | dylib_code_sign_drs
  | encryption_info_64
  | linker_option
  | linker_optimization_hint
  | version_min_tvos
  | version_min_watchos
  | note
  | build_version
  | dyld_exports_trie
  | dyld_chained_fixups
  | fileset_entry
  | atom_info
){
  A load command's type (@tt{cmd}), as used by
  @rhombus(macho.LinkEditDataCommand, ~class) and
  @rhombus(macho.RawCommand, ~class), where each enumerated
  symbol corresponds to the @tt{LC_} constant of the same
  name (in uppercase).
}

@doc(
  enum macho.SectionType
  | ~is_a Byte
  | regular
  | zerofill
  | cstring_literals
  | four_byte_literals
  | eight_byte_literals
  | literal_pointers
  | non_lazy_symbol_pointers
  | lazy_symbol_pointers
  | symbol_stubs
  | mod_init_func_pointers
  | mod_term_func_pointers
  | coalesced
  | gb_zerofill
  | interposing
  | sixteen_byte_literals
  | dtrace_dof
  | lazy_dylib_symbol_pointers
  | thread_local_regular
  | thread_local_zerofill
  | thread_local_variables
  | thread_local_variable_pointers
  | thread_local_init_function_pointers
  | init_func_offsets
){
  A section type (the low 8 bits of a section's flags),
  where each enumerated symbol corresponds to the @tt{S_}
  constant of the same name (in uppercase), with the
  exceptions of @rhombus(#'four_byte_literals),
  @rhombus(#'eight_byte_literals), and
  @rhombus(#'sixteen_byte_literals), which correspond to
  @tt{S_4BYTE_LITERALS}, @tt{S_8BYTE_LITERALS}, and
  @tt{S_16BYTE_LITERALS}.
}

@doc(
  enum macho.SectionAttribute
  | ~is_a PosInt
  | loc_reloc
  | ext_reloc
  | some_instructions
  | debug
  | self_modifying_code
  | live_support
  | no_dead_strip
  | strip_static_syms
  | no_toc
  | pure_instructions
){
  A section attribute, as found in
  @rhombus(macho.Section.attributes), where each enumerated
  symbol corresponds to the @tt{S_ATTR_} constant of the
  same name (in uppercase). Other attributes are represented
  as numbers with exactly one bit set, which must be among
  the high 24 bits of the section's flags.
}

@doc(
  enum macho.Platform
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | macos
  | ios
  | tvos
  | watchos
  | bridgeos
  | maccatalyst
  | iossimulator
  | tvossimulator
  | watchossimulator
  | driverkit
  | visionos
  | visionossimulator
  | firmware
  | sepos
  enum macho.Tool
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | clang
  | swift
  | ld
  | lld
  | metal
  | airlld
  | airnt
  | airnt_plugin
  | airpack
  | gpuarchiver
  | metal_framework
){
  A platform and a build tool, respectively, as used by
  @rhombus(macho.BuildVersionCommand, ~class), where each
  enumerated symbol corresponds to the @tt{PLATFORM_} or
  @tt{TOOL_} constant of the same name (in uppercase).
}

@doc(
  enum macho.StabType
  | ~is_a Int.in(0x20, 0xFF)
  | gsym
  | fname
  | fun
  | stsym
  | lcsym
  | bnsym
  | pc
  | ast
  | opt
  | rsym
  | sline
  | ensym
  | ssym
  | so
  | oso
  | lib
  | lsym
  | bincl
  | sol
  | params
  | version
  | olevel
  | psym
  | eincl
  | entry
  | lbrac
  | excl
  | rbrac
  | bcomm
  | ecomm
  | ecoml
  | leng
){
  The type of a @rhombus(macho.Stab, ~class) (its entire
  @tt{n_type}, which always has one of the @tt{N_STAB} bits
  set), where each enumerated symbol corresponds to the
  @tt{N_} constant of the same name (in uppercase).
}
