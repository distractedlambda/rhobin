#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhombus open
      rhobin/elf)

@(def elf_eval = make_rhombus_eval())

@examples(
  ~eval: elf_eval
  ~hidden:
    import rhobin/elf
)

@title(~tag: "elf"){ELF Object Files}

@docmodule(rhobin/elf)

The @rhombusmodname(rhobin/elf) library reads and writes
@hyperlink("https://gabi.xinuos.com/"){ELF} relocatable
object files (that is, the @filepath{.o} files produced by
compilers and assemblers on most Unix-like systems),
representing each as an immutable
@rhombus(elf.Object, ~class).

An object is little more than a list of @tech{sections},
plus a few header fields. The library interprets the
sections that tie an object together (string tables, symbol
tables, relocations, and section groups), and keeps the
contents of all other sections as raw bytes; any section can
therefore be inspected or replaced, and objects can be built
from scratch.

@local_table_of_contents()

@//=============================================================================
@section(~tag: "elf-model"){Representation}

Some ELF structures refer to others by index. Within this
library, a reference to a section is an index into
@rhombus(elf.Object.sections), and a reference to a symbol
is an index into @rhombus(elf.SymbolTableSection.symbols).
ELF reserves the first entry of both tables (the ``null''
section and symbol), so those entries are omitted from the
lists and supplied automatically when encoding; the section
at ELF index @rhombus(1), for instance, is at index
@rhombus(0) in @rhombus(elf.Object.sections). A reference
that can be absent (such as a relocation's symbol) is
@rhombus(#false) when absent, rather than @rhombus(0).

String tables are not stored directly. Instead, names are
stored in the sections and symbols that have them, and the
contents of each string table are synthesized during
encoding from the names that refer to it. Similarly, fields
that follow from other information (such as file offsets,
entry sizes, and the index of a symbol table's first
non-local symbol) are computed during encoding.

Names are byte strings rather than strings, since ELF gives
them no particular encoding (in particular, it does not
require them to be UTF-8); a name is therefore always an
@rhombus(ImmutableBytes, ~annot), which decoding reproduces
exactly. For convenience, however, a field written below as
@rhombus(Bytes || ReadableString, ~annot) also accepts a
mutable byte string (which is copied) or a string (which is
encoded as UTF-8), and converts it to an
@rhombus(ImmutableBytes, ~annot). Similarly, the contents of
a section are always an @rhombus(ImmutableBytes, ~annot),
but a mutable byte string is accepted (and copied) in their
place.

Many ELF fields hold values from an open-ended set of
constants. Each such field has an enumeration annotation
(e.g. @rhombus(elf.Machine, ~annot)) that names common
values as symbols, but that is also satisfied by any number
which fits the field. Decoding produces a symbol whenever
one is defined, and a number otherwise.

Decoding and then re-encoding an object preserves
everything this library represents, which includes all
section contents, but @italic{not} the original file
layout: offsets, padding, and the order of strings within
string tables may all change. Conversely, decoding an
encoded object produces an equal
@rhombus(elf.Object, ~class), as long as the original is in
the form that decoding produces; for example, it must use a
symbol, not a number, for any constant that has one, and an
@rhombus(elf.RawSection, ~class) only for a section that no
other class represents. Encoding is deterministic.

The following are not currently supported:
@itemlist(
  @item{Files other than relocatable objects (such as
  executables and shared libraries), and program headers.},

  @item{MIPS64 relocations, which use a nonstandard layout;
  MIPS64 relocation sections are decoded as
  @rhombus(elf.RawSection, ~class)s, and a MIPS64 object with
  an @rhombus(elf.RelocationSection, ~class) can't be
  encoded.},

  @item{Section-group flags other than @tt{GRP_COMDAT}, and
  nonzero link, info, and entry-size fields of
  @tt{SHT_NOBITS} sections; these are dropped when
  decoding.})

@//=============================================================================
@section(~tag: "elf-object"){Objects}

@doc(
  class elf.Object(
    ~cls: cls :: elf.Class = #'elf64,
    ~byte_order: byte_order :: elf.ByteOrder = #'little,
    ~os_abi: os_abi :: elf.OsAbi = #'none,
    ~abi_version: abi_version :: Byte = 0,
    ~machine: machine :: elf.Machine,
    ~flags: flags :: Int.in(0, 0xFFFFFFFF) = 0,
    ~sections: sections :: List.of(elf.Section) = [],
    ~section_names: section_names :: maybe(Nat) = #false)
){
  Represents an ELF relocatable object file.

  The @rhombus(cls) and @rhombus(byte_order) determine the
  file's encoding (32-bit or 64-bit, and little-endian or
  big-endian, respectively). The @rhombus(os_abi),
  @rhombus(abi_version), @rhombus(machine), and
  @rhombus(flags) correspond directly to the ELF header's
  @tt{EI_OSABI}, @tt{EI_ABIVERSION}, @tt{e_machine}, and
  @tt{e_flags} fields.

  The @rhombus(section_names) refers to the
  @rhombus(elf.StringTableSection, ~class) that holds
  section names (ELF's @tt{e_shstrndx}); it can be
  @rhombus(#false) only if every section's name is
  @rhombus("").

  Cross-references among sections and symbols are not
  checked when an object is constructed, but only once it is
  encoded.

  @examples(
    ~eval: elf_eval
    ~defn:
      def obj:
        elf.Object(
          ~machine: #'aarch64,
          ~section_names: 0,
          ~sections: [
            elf.StringTableSection(~name: ".strtab"),
            elf.RawSection(
              ~name: ".text",
              ~flags: {#'alloc, #'execinstr},
              ~alignment: 4,
              // mov w0, #42; ret
              ~content: #"\x40\x05\x80\x52\xC0\x03\x5F\xD6"),
            elf.SymbolTableSection(
              ~name: ".symtab",
              ~alignment: 8,
              ~string_table: 0,
              ~symbols: [
                elf.Symbol(
                  ~name: "answer",
                  ~type: #'func,
                  ~binding: #'global,
                  ~size: 8,
                  ~section: 1)])])
    ~repl:
      def bstr = obj.to_bytes()
      bstr.length()
      elf.Object.from_bytes(bstr) == obj
      (obj with (cls = #'elf32)).to_bytes().length()
  )
}

@doc(
  fun elf.Object.read(in :: Port.Input = Port.Input.current())
    :: elf.Object
  fun elf.Object.from_bytes(bstr :: Bytes) :: elf.Object
){
  Decodes an object file, either reading it from
  @rhombus(in) (until an end-of-file) or taking it from
  @rhombus(bstr).

  Decoding fails with an error if the input is not a
  well-formed ELF relocatable object file, including when a
  table's entry size is nonstandard, or when a reference to
  a section, symbol, or string is out of range. However,
  decoding tolerates a section alignment that is not a power
  of two and a local symbol that follows a non-local one,
  even though such an object can't be encoded again until
  they are corrected.

  A string table is decoded as an
  @rhombus(elf.StringTableSection, ~class) only if it holds
  section names or a symbol table's symbol names; otherwise,
  it is decoded as an @rhombus(elf.RawSection, ~class).
  Likewise, a relocation section, section group, or
  extended-index section with an unusual link or info field
  is decoded as an @rhombus(elf.RawSection, ~class).

  @rhombusblock(
    def obj:
      Port.Input.using ~file "hello.o":
        elf.Object.read()
    for (sec in obj.sections):
      println(sec.name, " ", sec.section_type)
  )
}

@doc(
  method (obj :: elf.Object).write(out :: Port.Output = Port.Output.current())
    :: Void
  method (obj :: elf.Object).to_bytes() :: Bytes
){
  Encodes @rhombus(obj) as an object file, either writing it
  to @rhombus(out) or returning it as a byte string.

  Encoding lays out the ELF header, followed by the contents
  of each section in order (aligned as specified), followed
  by the section headers. When the number of sections or the
  index of the section-name table is too large to fit in the
  ELF header, encoding falls back to ELF's extended section
  numbering.

  Encoding fails with an error if @rhombus(obj) is
  inconsistent, such as when a reference to a section or
  symbol is out of range or refers to the wrong kind of
  section, when a value does not fit in its field (which may
  depend on @rhombus(elf.Object.cls)), when a local symbol
  follows a non-local one, or when a name contains a NUL
  character.
}

@//=============================================================================
@section(~tag: "elf-sections"){Sections}

@doc(
  class elf.Section(
    ~name: name :: Bytes || ReadableString = #"",
    ~flags: flags :: Set.of(elf.SectionFlag) = Set{},
    ~address: address :: Nat = 0,
    ~alignment: alignment :: Nat = 1,
  ):
    nonfinal
  property (sec :: elf.Section).section_type :: elf.SectionType
){
  A @deftech{section} of an object file. This class is
  abstract, with each kind of section represented by a
  subclass.

  The @rhombus(flags) are the section's flags
  (@tt{sh_flags}), and the @rhombus(address) is its address
  (which is always @rhombus(0) in typical relocatable
  objects). The @rhombus(alignment) is the section's
  required alignment, and must be either @rhombus(0) or a
  power of two (where both @rhombus(0) and @rhombus(1) mean
  ``no alignment''); it applies both when the section is
  loaded and to the placement of the section's contents
  within the file.

  The @rhombus(elf.Section.section_type) property reports
  the ELF section type (@tt{sh_type}) that the section will
  have once encoded.
}

@doc(
  class elf.RawSection(
    ~type: type :: elf.SectionType = #'progbits,
    ~content: content :: Bytes = #"",
    ~link: link :: maybe(Nat) = #false,
    ~info: info :: Int.in(0, 0xFFFFFFFF) = 0,
    ~entry_size: entry_size :: Nat = 0,
  ):
    extends elf.Section
){
  A section whose contents are kept as raw bytes. This
  covers code, data, debug information, and notes, as well
  as any section type that this library does not otherwise
  interpret.

  The @rhombus(link) refers to a section (ELF's
  @tt{sh_link}), as used by sections with the
  @rhombus(#'link_order) flag, among others. The
  @rhombus(info) is kept as a plain number (ELF's
  @tt{sh_info}), since its meaning depends on the section
  type; for types where it refers to a section, it holds an
  ELF section index, which is one @italic{more} than the
  corresponding index into @rhombus(elf.Object.sections).
}

@doc(
  class elf.NoBitsSection(~size: size :: Nat = 0):
    extends elf.Section
){
  A section that occupies @rhombus(size) bytes in memory,
  but no space in the file (@tt{SHT_NOBITS}); @tt{.bss} is
  the most common example.
}

@doc(
  class elf.StringTableSection():
    extends elf.Section
){
  A string table (@tt{SHT_STRTAB}), whose contents are
  synthesized during encoding. If it is the object's
  @rhombus(elf.Object.section_names) table, then it holds
  the names of the object's sections; additionally, it holds
  the names of the symbols in each
  @rhombus(elf.SymbolTableSection, ~class) that refers to
  it. A single table can serve both purposes, as is typical
  for LLVM-produced objects.

  Each distinct name is stored only once, and a name that is
  a suffix of another shares its storage.
}

@doc(
  class elf.SymbolTableSection(
    ~string_table: string_table :: Nat,
    ~symbols: symbols :: List.of(elf.Symbol) = [],
  ):
    extends elf.Section
){
  A symbol table (@tt{SHT_SYMTAB}), whose symbols' names are
  stored in the @rhombus(elf.StringTableSection, ~class)
  referred to by @rhombus(string_table).

  All symbols with @rhombus(#'local) binding must precede
  all others.
}

@doc(
  class elf.SymbolIndexSection(~symbol_table: symbol_table :: Nat):
    extends elf.Section
){
  Extended section indices (@tt{SHT_SYMTAB_SHNDX}) for the
  @rhombus(elf.SymbolTableSection, ~class) referred to by
  @rhombus(symbol_table), with contents that are
  synthesized during encoding.

  A symbol table needs one of these sections iff any of its
  symbols is defined in a section whose ELF index is
  @tt{SHN_LORESERVE} (@rhombus(0xFF00)) or greater, which
  can happen in objects with many sections.
}

@doc(
  class elf.RelocationSection(
    ~symbol_table: symbol_table :: Nat,
    ~target: target :: Nat,
    ~rela: rela :: Boolean = #true,
    ~relocations: relocations :: List.of(elf.Relocation) = [],
  ):
    extends elf.Section
){
  Relocations to apply to the section referred to by
  @rhombus(target), with symbols drawn from the
  @rhombus(elf.SymbolTableSection, ~class) referred to by
  @rhombus(symbol_table).

  When @rhombus(rela) is @rhombus(#true), the section has
  type @tt{SHT_RELA}, and each relocation stores its own
  addend. Otherwise, the section has type @tt{SHT_REL}, the
  addends are implicit in the target section's contents, and
  each relocation's @rhombus(elf.Relocation.addend) must be
  @rhombus(0).

  Relocation sections in typical objects have the
  @rhombus(#'info_link) flag, but it is @italic{not} added
  automatically.
}

@doc(
  class elf.GroupSection(
    ~symbol_table: symbol_table :: Nat,
    ~signature: signature :: Nat,
    ~comdat: comdat :: Boolean = #true,
    ~members: members :: List.of(Nat) = [],
  ):
    extends elf.Section
){
  A section group (@tt{SHT_GROUP}), whose @rhombus(members)
  are sections that a linker keeps or discards as a unit
  (and which typically have the @rhombus(#'group) flag).

  The @rhombus(signature) refers to a symbol in the
  @rhombus(elf.SymbolTableSection, ~class) referred to by
  @rhombus(symbol_table), and @rhombus(comdat) determines
  whether the group is a COMDAT group; among COMDAT groups
  with the same signature, a linker keeps only one.
}

@//=============================================================================
@section(~tag: "elf-symbols"){Symbols and Relocations}

@doc(
  class elf.Symbol(
    ~name: name :: Bytes || ReadableString = #"",
    ~value: value :: Nat = 0,
    ~size: size :: Nat = 0,
    ~type: type :: elf.SymbolType = #'notype,
    ~binding: binding :: elf.SymbolBinding = #'local,
    ~visibility: visibility :: elf.SymbolVisibility = #'default,
    ~other: other :: Byte = 0,
    ~section: section :: elf.SymbolSection = #'undefined)
){
  A symbol in an @rhombus(elf.SymbolTableSection, ~class).

  The @rhombus(type) and @rhombus(binding) are stored
  together in ELF's @tt{st_info}, while the
  @rhombus(visibility) and @rhombus(other) are stored
  together in @tt{st_other}. More specifically, the
  @rhombus(other) holds the processor-specific bits of
  @tt{st_other}, and its two low bits (which hold the
  visibility) must be @rhombus(0).

  The @rhombus(section) refers to the section that defines
  the symbol, or else is one of the special values described
  by @rhombus(elf.SymbolSection, ~annot).
}

@doc(
  enum elf.SymbolSection
  | undefined
  | absolute
  | common
  | ~is_a Nat
  | ~is_a elf.ReservedSection
){
  Where a symbol is defined, which is one of the following:
  @itemlist(
    @item{a section, referred to by index;},

    @item{@rhombus(#'undefined) (@tt{SHN_UNDEF}), for a
    symbol that is not defined in the object;},

    @item{@rhombus(#'absolute) (@tt{SHN_ABS}), for a symbol
    whose value is not relative to any section;},

    @item{@rhombus(#'common) (@tt{SHN_COMMON}), for a common
    symbol that has yet to be allocated; or},

    @item{an @rhombus(elf.ReservedSection, ~class), for any
    other reserved index.})
}

@doc(
  class elf.ReservedSection(index :: Int.in(0xFF00, 0xFFFE))
){
  A reserved section index (from @tt{SHN_LORESERVE} through
  @tt{SHN_HIRESERVE}, excluding @tt{SHN_XINDEX}) that has no
  name in @rhombus(elf.SymbolSection, ~annot), such as a
  processor-specific index for large or small common
  symbols. The @rhombus(index) cannot be @tt{SHN_ABS}
  (@rhombus(0xFFF1)) or @tt{SHN_COMMON} (@rhombus(0xFFF2)),
  since those are represented by @rhombus(#'absolute) and
  @rhombus(#'common).
}

@doc(
  class elf.Relocation(
    ~offset: offset :: Nat,
    ~type: type :: Nat,
    ~symbol: symbol :: maybe(Nat) = #false,
    ~addend: addend :: Int = 0)
){
  A relocation in an
  @rhombus(elf.RelocationSection, ~class); that is, an
  instruction to adjust the target section's contents at
  @rhombus(offset), in the manner specified by the
  processor-specific @rhombus(type), using the value of the
  referenced @rhombus(symbol) (if any) and the
  @rhombus(addend).

  In a 32-bit object, the @rhombus(type) must fit in 8 bits,
  and the symbol's index in 24 bits.
}

@//=============================================================================
@section(~tag: "elf-enums"){Enumerations}

@doc(
  enum elf.Class
  | elf32
  | elf64
  enum elf.ByteOrder
  | little
  | big
){
  An object's word size (@tt{ELFCLASS32} or
  @tt{ELFCLASS64}) and byte order (@tt{ELFDATA2LSB} or
  @tt{ELFDATA2MSB}), respectively.
}

@doc(
  enum elf.OsAbi
  | ~is_a Byte
  | none
  | hpux
  | netbsd
  | gnu
  | hurd
  | solaris
  | aix
  | irix
  | freebsd
  | tru64
  | modesto
  | openbsd
  | openvms
  | nsk
  | aros
  | fenixos
  | cloudabi
  | standalone
){
  An operating system or ABI (@tt{EI_OSABI}), where each
  enumerated symbol corresponds to the @tt{ELFOSABI_}
  constant of the same name (in uppercase).
  Architecture-specific values (@rhombus(64) and up, except
  for @rhombus(#'standalone)) are represented as numbers.
}

@doc(
  enum elf.Machine
  | ~is_a Int.in(0, 0xFFFF)
  | none
  | m32
  | sparc
  | x86
  | m68k
  | m88k
  | i860
  | mips
  | mips_rs3_le
  | ppc
  | ppc64
  | s390
  | spu
  | arm
  | alpha
  | sh
  | sparcv9
  | ia_64
  | x86_64
  | avr
  | xtensa
  | msp430
  | hexagon
  | aarch64
  | cuda
  | amdgpu
  | riscv
  | lanai
  | bpf
  | ve
  | csky
  | loongarch
){
  A machine architecture (@tt{e_machine}), where each
  enumerated symbol corresponds to the @tt{EM_} constant of
  the same name (in uppercase), with the exceptions of
  @rhombus(#'x86) for @tt{EM_386}, @rhombus(#'m68k) for
  @tt{EM_68K}, @rhombus(#'m88k) for @tt{EM_88K}, and
  @rhombus(#'i860) for @tt{EM_860}.
}

@doc(
  enum elf.SectionType
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | null
  | progbits
  | symtab
  | strtab
  | rela
  | hash
  | dynamic
  | note
  | nobits
  | rel
  | shlib
  | dynsym
  | init_array
  | fini_array
  | preinit_array
  | group
  | symtab_shndx
  | relr
  | crel
  | android_rel
  | android_rela
  | llvm_odrtab
  | llvm_linker_options
  | llvm_addrsig
  | llvm_dependent_libraries
  | llvm_sympart
  | llvm_part_ehdr
  | llvm_part_phdr
  | llvm_call_graph_profile
  | llvm_bb_addr_map
  | llvm_offloading
  | llvm_lto
  | llvm_jt_sizes
  | llvm_cfi_jump_table
  | llvm_call_graph
  | android_relr
  | gnu_sframe
  | gnu_attributes
  | gnu_hash
  | gnu_verdef
  | gnu_verneed
  | gnu_versym
){
  A section type (@tt{sh_type}), where each enumerated
  symbol corresponds to the @tt{SHT_} constant of the same
  name (in uppercase). Processor-specific types
  (@rhombus(0x70000000) through @rhombus(0x7FFFFFFF)), whose
  meanings vary by machine, are represented as numbers.
}

@doc(
  enum elf.SectionFlag
  | ~is_a PosInt
  | write
  | alloc
  | execinstr
  | merge
  | strings
  | info_link
  | link_order
  | os_nonconforming
  | group
  | tls
  | compressed
  | gnu_retain
  | exclude
){
  A section flag, as found in @rhombus(elf.Section.flags),
  where each enumerated symbol corresponds to the @tt{SHF_}
  constant of the same name (in uppercase). Other flags
  (including processor-specific ones) are represented as
  numbers with exactly one bit set.
}

@doc(
  enum elf.SymbolType
  | ~is_a Int.in(0, 15)
  | notype
  | object
  | func
  | section
  | file
  | common
  | tls
  | gnu_ifunc
  enum elf.SymbolBinding
  | ~is_a Int.in(0, 15)
  | local
  | global
  | weak
  | gnu_unique
  enum elf.SymbolVisibility
  | default
  | internal
  | hidden
  | protected
){
  A symbol's type, binding, and visibility, respectively,
  where each enumerated symbol corresponds to the
  @tt{STT_}, @tt{STB_}, or @tt{STV_} constant of the same
  name (in uppercase).
}
