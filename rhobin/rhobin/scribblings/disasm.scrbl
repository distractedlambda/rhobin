#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhombus open
      ffi open
      rhobin/elf
      rhobin/macho
      rhobin/aarch64
      rhobin/x86
      rhobin/jitlink
      rhobin/disasm)

@(def disasm_eval = make_rhombus_eval())

@examples(
  ~eval: disasm_eval
  ~hidden:
    import:
      rhobin/elf
      rhobin/disasm
)

@title(~tag: "disasm"){Disassembly}

@docmodule(rhobin/disasm)

The @rhombusmodname(rhobin/disasm) library disassembles
relocatable object files, in the manner of @tt{llvm-objdump
-d}: it decodes the code sections of an ELF object (as read
by @rhombusmodname(rhobin/elf)) or a Mach-O object (as read
by @rhombusmodname(rhobin/macho)), for AArch64 or for x86 in
its 64-bit or 32-bit form, and presents the instructions in
terms of the object's symbols and relocations. It also
disassembles raw code, such as the output of a JIT compiler,
in terms of whatever symbols a client knows.

The library is a layer over the instruction-set libraries
@rhombusmodname(rhobin/aarch64) and
@rhombusmodname(rhobin/x86), which know nothing about object
files; they map bytes to instructions, and instructions to
text, while this library decides which bytes are code, and
what to call the addresses and relocated fields that the
instructions refer to.

A disassembled object is a @rhombus(disasm.Listing, ~class),
which holds the object's sections with contents, each as a
list of @deftech{lines}: a @rhombus(disasm.Label, ~class)
for each symbol defined in the section, a
@rhombus(disasm.Code, ~class) for each instruction (holding
the decoded @rhombus(aarch64.Instruction, ~class) or
@rhombus(x86.Instruction, ~class) itself), and a
@rhombus(disasm.Data, ~class) for bytes that are not
instructions. A listing is plain, immutable data, which a
client can inspect as it likes; in addition, a listing can
be rendered in two ways:
@itemlist(
  @item{as text in the style of @tt{llvm-objdump -d}, for
  people to read (@rhombus(disasm.Listing.to_string)); and},

  @item{as GNU assembly that LLVM's assembler turns back
  into an object with the same contents and relocations,
  for tools to consume
  (@rhombus(disasm.Listing.to_assembly)).})

@deftech{Symbolization} is what makes a listing more than a
sequence of decoded instructions. Each relocation that
applies to an instruction is attached to the instruction's
line (as a @rhombus(disasm.Relocation, ~class), a
format-neutral form of an ELF or Mach-O relocation), and
where it modifies a field of the instruction (a branch
target, an immediate, a displacement, and so on), the field
is replaced by a @rhombus(disasm.Expr, ~class) that spells
the relocation as an assembler would: @tt{b puts},
@tt{add x0, x0, :lo12:message}, @tt{adrp x8,
_counter@"@"GOTPAGE}, @tt{movq ext_var@"@"GOTPCREL(%rip),
%rax}, and so on. A PC-relative target that no relocation
applies to (such as that of a branch within a section) is
recorded as a @rhombus(disasm.Location, ~class) instead,
which the text presents as a comment naming the nearest
preceding label (as in @tt{<classify+0x30>}), and which the
assembly presents as a label.

@examples(
  ~eval: disasm_eval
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
            // adrp x0, 0; add x0, x0, #0; b 0
            ~content: #"\x00\x00\x00\x90\x00\x00\x00\x91\x00\x00\x00\x14"),
          elf.RawSection(
            ~name: ".rodata",
            ~flags: {#'alloc},
            ~content: #"hello\0"),
          elf.SymbolTableSection(
            ~name: ".symtab",
            ~alignment: 8,
            ~string_table: 0,
            ~symbols: [
              elf.Symbol(
                ~name: "greet", ~type: #'func, ~binding: #'global,
                ~size: 12, ~section: 1),
              elf.Symbol(
                ~name: "message", ~type: #'object, ~binding: #'global,
                ~size: 6, ~section: 2),
              elf.Symbol(~name: "puts", ~binding: #'global)]),
          elf.RelocationSection(
            ~name: ".rela.text",
            ~flags: {#'info_link},
            ~alignment: 8,
            ~symbol_table: 3,
            ~target: 1,
            ~relocations: [
              // R_AARCH64_ADR_PREL_PG_HI21
              elf.Relocation(~offset: 0, ~type: 275, ~symbol: 1),
              // R_AARCH64_ADD_ABS_LO12_NC
              elf.Relocation(~offset: 4, ~type: 277, ~symbol: 1),
              // R_AARCH64_JUMP26
              elf.Relocation(~offset: 8, ~type: 282, ~symbol: 2)])])
  ~repl:
    def listing = disasm.disassemble(obj)
    print(listing.to_string(~relocations: #true))
    print(listing.to_assembly())
)

@local_table_of_contents()

@//=============================================================================
@section(~tag: "disasm-objects"){Disassembling Objects}

@doc(
  fun disasm.disassemble(
    obj :: elf.Object || macho.Object,
    ~sections: sections :: maybe(
      List.of(String || Bytes) || Function.of_arity(1)) = #false,
    ~demangle: demangle :: maybe(Function.of_arity(1)) = #false,
  ) :: disasm.Listing
){
  Disassembles @rhombus(obj), producing a listing of its
  sections with contents, in which its @tech{code sections}
  are decoded as instructions, with @tech{symbolization}
  from its symbols and relocations.

  The sections with contents are those that an assembler
  would have to reproduce from assembly: every
  @rhombus(elf.RawSection, ~class) and
  @rhombus(elf.NoBitsSection, ~class) of an ELF object (but
  not its string tables, symbol tables, relocation sections,
  or section groups, which merely tie the others together),
  and every section of a Mach-O object. Unless
  @rhombus(sections) is provided, the
  @deftech{code sections} among them are those that the
  object marks as holding instructions: ELF sections with
  the @rhombus(#'execinstr) flag, and Mach-O sections with
  the @rhombus(#'pure_instructions) or
  @rhombus(#'some_instructions) attribute. Otherwise,
  @rhombus(sections) selects the code sections instead,
  either as a list of names (each a byte string, or a string
  that stands for its UTF-8 encoding) or as a predicate on
  names. The predicate is called once for each section that
  is not zero-fill, with the section's full name (i.e., its
  @rhombus(disasm.Section.full_name), as an
  @rhombus(ImmutableBytes, ~annot)), which for Mach-O
  includes the segment's name, as in @tt{__TEXT,__text}. A
  name in a list selects a section by its full name if it
  contains a comma, and by its plain name otherwise; so, for
  Mach-O, @rhombus("__TEXT,__const") selects only the
  @tt{__const} section of the @tt{__TEXT} segment, while
  @rhombus("__const") selects the @tt{__const} sections of
  every segment (as with @tt{llvm-objdump -j}). In either
  case, a zero-fill section is never a code section, and the
  lines of a section that is not a code section are only
  labels and data.

  The lines of a code section are found by decoding it from
  each of its @deftech{boundaries} to the next, where the
  boundaries are its start, its end, the offsets of its
  labels, and the starts and ends of the ranges that the
  object marks as data in code. In an ELF object for
  AArch64, mapping symbols mark those ranges (@tt{$d} starts
  data, such as a jump table or a literal pool, and @tt{$x}
  starts code again); in a Mach-O object,
  @tt{LC_DATA_IN_CODE} entries do. The bytes of such a range
  become @rhombus(disasm.Data, ~class) lines, as do any
  bytes at the end of a region that do not make up a whole
  instruction (such as a partial AArch64 word). Since
  decoding restarts at every boundary, a label always starts
  a line, even if the bytes before it do not end an
  instruction.

  @margin_note{Data in x86 code is decoded as instructions
  (just as @tt{llvm-objdump} decodes it) unless the object
  marks it as data. Clang's x86-64 output for Mach-O, for
  instance, has jump tables in @tt{__text} without
  @tt{LC_DATA_IN_CODE} entries, which therefore appear as
  nonsensical instructions; they still reassemble exactly,
  however.}

  Every symbol defined in a section gives a
  @rhombus(disasm.Label, ~class), except for ELF section,
  file, and mapping symbols; several symbols at the same
  offset give several labels. Every relocation of a section
  gives a @rhombus(disasm.Relocation, ~class), which is
  attached to the line whose bytes it applies to; for an
  instruction, it also gives a @rhombus(disasm.Ref, ~class)
  that replaces the field it modifies, provided that LLVM's
  assembly syntax has a form of that field for the
  relocation's type. The @rhombus(demangle) function, if
  any, becomes the listing's @tech{demangler}.

  The supported objects are ELF objects for AArch64
  (@rhombus(#'aarch64)), x86-64 (@rhombus(#'x86_64)), and
  32-bit x86 (@rhombus(#'x86)), and Mach-O objects for arm64
  (@rhombus(#'arm64)), x86-64 (@rhombus(#'x86_64)), and
  32-bit x86 (@rhombus(#'x86)); disassembling an object for
  any other machine fails with an error.

  @rhombusblock(
    def obj = elf.Object.from_bytes(bstr)
    print(disasm.disassemble(obj).to_string())
    print(
      disasm.disassemble(obj, ~sections: [".text.startup"])
        .to_string(~relocations: #true))
  )
}

@doc(
  enum disasm.Arch
  | aarch64
  | x86_64
  | x86
){
  An instruction-set architecture: AArch64
  (@rhombus(#'aarch64)), which
  @rhombusmodname(rhobin/aarch64) decodes, or x86 in its
  64-bit (@rhombus(#'x86_64)) or 32-bit (@rhombus(#'x86))
  mode, which @rhombusmodname(rhobin/x86) decodes.
}

@doc(
  enum disasm.Format
  | elf
  | macho
  | raw
){
  What a listing was disassembled from: an ELF object
  (@rhombus(#'elf)), a Mach-O object (@rhombus(#'macho)), or
  raw code (@rhombus(#'raw)), as given to
  @rhombus(disasm.disassemble_bytes).
}

@//=============================================================================
@section(~tag: "disasm-raw"){Raw Code}

Code that is not in an object file, such as the code that a
JIT compiler has just generated (or that
@rhombusmodname(rhobin/jitlink) has loaded into memory), can
be disassembled with @rhombus(disasm.disassemble_bytes),
which takes the code's bytes and address in place of an
object, and the names of whatever addresses a client knows
in place of the object's symbols. Without relocations, no
field is replaced by an expression; PC-relative targets are
still named, however, after the nearest symbol at or before
them (whether inside the code or outside it). The assembly
of raw code names them in the same way, as a symbol's label
(such as @tt{bl helper}) or as an offset from a symbol
(such as @tt{b log+0x10}), where a symbol outside the code
is set to its address relative to the code (as by @tt{.set
log, . + 0xefe4} after the code); since the assembler then
resolves every target, the assembly still reassembles to
the same bytes, whatever address the code is assembled
at.

For example, a client of @rhombusmodname(rhobin/jitlink) can
disassemble a function where the linker loaded it, given
its @rhombus(size) (from its symbol in the object, for
instance), by copying its bytes with @rhombusmodname(ffi):

@rhombusblock(
  def entry = linker.resolve("entry")
  def code = Bytes.make(size, 0)
  memcpy(cast ~from (bytes_ptr_t) ~to (ptr_t) code, entry, size)
  def listing:
    disasm.disassemble_bytes(
      code,
      ~arch: #'aarch64,
      ~address: ptr_to_uintptr(entry),
      ~symbols: {
        "entry": ptr_to_uintptr(entry),
        "log_value": ptr_to_uintptr(linker.resolve("log_value"))})
  print(listing.to_string())
)

@doc(
  fun disasm.disassemble_bytes(
    bstr :: Bytes,
    ~arch: arch :: disasm.Arch,
    ~address: address :: Nat = 0,
    ~symbols: symbols :: Map = {},
    ~demangle: demangle :: maybe(Function.of_arity(1)) = #false,
  ) :: disasm.Listing
){
  Disassembles @rhombus(bstr) as code for @rhombus(arch),
  where the first byte is at @rhombus(address). The result's
  @rhombus(disasm.Listing.format) is @rhombus(#'raw), and it
  has a single @tech{code section}, named @tt{.text}, whose
  @rhombus(disasm.Section.index) is @rhombus(0), and whose
  address and size are those of the code.

  The @rhombus(symbols) map names (each a byte string, or a
  string that stands for its UTF-8 encoding) to addresses.
  Each symbol whose address is in the code (or at its end)
  gives a @rhombus(disasm.Label, ~class), and is therefore a
  @tech{boundary} of decoding, while the others serve only
  to name targets outside the code. The listing's
  @rhombus(disasm.Listing.symbols) are all of the symbols,
  each as a list of its address and its name (as an
  @rhombus(ImmutableBytes, ~annot)), sorted by address and
  then by name, and its @rhombus(disasm.Listing.object) is
  @rhombus(#false). The @rhombus(demangle) function, if any,
  becomes the listing's @tech{demangler}.

  @examples(
    ~eval: disasm_eval
    ~defn:
      def code:
        #"\xFD\x7B\xBF\xA9" // stp x29, x30, [sp, #-0x10]!
          ++ #"\xFD\x03\x00\x91" // mov x29, sp
          ++ #"\x03\x00\x00\x94" // bl 0xc
          ++ #"\xFD\x7B\xC1\xA8" // ldp x29, x30, [sp], #0x10
          ++ #"\x00\x3C\x00\x14" // b .+0xf000
          ++ #"\x00\x05\x80\x52" // mov w0, #0x28
          ++ #"\xC0\x03\x5F\xD6" // ret
      def raw:
        disasm.disassemble_bytes(
          code,
          ~arch: #'aarch64,
          ~address: 0x10000,
          ~symbols: {"entry": 0x10000, "helper": 0x10014, "log": 0x1F000})
    ~repl:
      print(raw.to_string())
      print(raw.to_assembly())
  )
}

@//=============================================================================
@section(~tag: "disasm-listings"){Listings}

@doc(
  class disasm.Listing(
    ~format: format :: disasm.Format,
    ~arch: arch :: disasm.Arch,
    ~sections: sections :: List.of(disasm.Section),
    ~object: object :: maybe(elf.Object || macho.Object) = #false,
    ~symbols: symbols :: List.of(List) = [],
    ~demangle: demangle :: maybe(Function.of_arity(1)) = #false,
  )
){
  A disassembled object or piece of raw code, as
  @rhombus(disasm.disassemble) and
  @rhombus(disasm.disassemble_bytes) produce it.

  The @rhombus(format) and @rhombus(arch) are those of what
  was disassembled, and the @rhombus(sections) are its
  sections with contents, in the object's order. The
  @rhombus(object) is the @rhombus(elf.Object, ~class) or
  @rhombus(macho.Object, ~class) itself, or
  @rhombus(#false) for raw code. The @rhombus(symbols) are
  the symbols of raw code, as
  @rhombus(disasm.disassemble_bytes) describes them, and are
  empty for an object, whose symbols are in its
  @rhombus(object) (and in its
  @rhombus(disasm.Label, ~class) lines). The
  @rhombus(demangle) function is the listing's
  @tech{demangler}, if any.

  The renderings consult the @rhombus(object) for what the
  @tech{lines} do not record, such as the attributes of
  symbols and sections, and the @rhombus(symbols) for the
  names of targets outside raw code; the @rhombus(object) or
  @rhombus(symbols) of a listing that a client constructs
  (perhaps from the parts of another listing) should
  therefore be those that its @rhombus(sections) came
  from.
}

@doc(
  method (listing :: disasm.Listing).with_demangle(
    demangle :: maybe(Function.of_arity(1)),
  ) :: disasm.Listing
){
  Returns a listing like @rhombus(listing), but with
  @rhombus(demangle) as its @tech{demangler} (or with no
  demangler, if @rhombus(demangle) is @rhombus(#false)).
  Since a listing's demangler affects only its text, this is
  the way to supply a demangler that depends on the listing
  itself, such as one that @rhombus(disasm.filter_demangler)
  makes for the listing's @rhombus(disasm.Listing.names).
}

@doc(
  property (listing :: disasm.Listing).names
    :: List.of(ImmutableBytes)
){
  The names that the text of @rhombus(listing) can show, as
  the object has them: those of its labels, those of the
  symbols of its relocations (which, for a section-relative
  relocation, is the name of a section, and which include
  the subtracted symbols of Mach-O relocation pairs), and,
  for raw code, those of the symbols that name targets
  outside the code. Each name appears once, where it first
  appears in the @tech{lines} of the listing's sections (in
  order), with a label's name before the names of the
  relocations of the line that follows it.
}

@doc(
  property (listing :: disasm.Listing).triple :: String
){
  An LLVM target triple for assembling the assembly of
  @rhombus(listing) (as by @tt{llvm-mc -filetype=obj
  -triple=@italic{triple}}): @rhombus("aarch64-linux-gnu"),
  @rhombus("x86_64-linux-gnu"), or
  @rhombus("i386-linux-gnu") for an ELF object (or
  @rhombus("aarch64_be-linux-gnu") for big-endian data, and
  @rhombus("aarch64-linux-gnu_ilp32"),
  @rhombus("aarch64_be-linux-gnu_ilp32"), or
  @rhombus("x86_64-linux-gnux32") for the 32-bit class);
  @rhombus("arm64-apple-macos"),
  @rhombus("x86_64-apple-macos"), or
  @rhombus("i386-apple-macos") for a Mach-O object; and
  @rhombus("aarch64"), @rhombus("x86_64"), or
  @rhombus("i386") for raw code, which LLVM assembles into
  an ELF object.
}

@//=============================================================================
@section(~tag: "disasm-text"){Text}

The text of a listing resembles the output of
@tt{llvm-objdump -d} (or @tt{llvm-objdump -d -r}, with
relocations), and shows only the listing's
@tech{code sections}. Each begins with a
@tt{Disassembly of section @italic{name}:} line, and then
presents the section's @tech{lines} in order:
@itemlist(
  @item{A label is a line of its address (as 16 hexadecimal
  digits, or 8 for 32-bit x86) and its name in angle
  brackets, after a blank line. A section that has no label
  at its start begins with such a line for the section's own
  name instead.},

  @item{An instruction is a line of its address, its bytes
  (as one word for AArch64, and as a sequence of bytes for
  x86), its mnemonic, and its operands, separated by tabs.
  A relocated field is replaced by its expression, such as
  @tt{:got_lo12:ext_var} or @tt{ext_fn@"@"PLT}, where
  @tt{llvm-objdump} would print the value in place (usually
  zero). An instruction's PC-relative target that is not
  relocated is followed by a comment, such as
  @tt{<classify+0x30>}, which names its location relative to
  the nearest preceding label; the comment of an x86
  RIP-relative memory operand also gives the target's
  address, as in @tt{# 0x48 <table+0x8>}.},

  @item{Data is a line of @tt{.word} for each full word, and
  of @tt{.byte} for each byte that remains, for AArch64, and
  a line of @tt{.byte} for each eight bytes (or fewer, at
  the end) for x86.},

  @item{A relocation, if relocations are shown, is a line
  after the instruction or data that it applies to, which
  gives its address, its type, and its symbol (or @tt{*ABS*}
  without one) and addend, as in @tt{R_AARCH64_CALL26
  helper+0x8}; for a scattered relocation (of 32-bit x86
  Mach-O), it instead gives the address that the relocation
  refers to, and the subtracted address if any, each
  relative to the nearest preceding label, as in
  @tt{GENERIC_RELOC_SECTDIFF _counter-(_classify+0xb)}.})

Where several labels share a location, the comments that
name it use the one that is most likely the name of
something in the source program, preferring a symbol that a
compiler would write over an assembler's temporary symbol
(such as @tt{.Ltmp3} for ELF, or @tt{ltmp0} or @tt{l_.str}
for Mach-O), a global symbol over a local one, and a symbol
with a type (of a function or an object) over one without.
In an ELF object, a section-relative relocation's expression
names the section itself, as in @tt{.rodata+0x10}; in a
Mach-O object, it names the location's label instead.

@doc(
  method (listing :: disasm.Listing).to_string(
    ~relocations: relocations :: Any.to_boolean = #false,
    ~aliases: aliases :: Any.to_boolean = #true,
    ~syntax: syntax :: Any.of(#'att, #'intel) = #'att,
    ~raw_bytes: raw_bytes :: Any.to_boolean = #true,
    ~symbolize: symbolize :: Any.to_boolean = #true,
  ) :: String
){
  Renders the @tech{code sections} of @rhombus(listing) as
  text, as described above, with names as the listing's
  @tech{demangler} gives them.

  If @rhombus(relocations) is true, each line is followed by
  the lines of its relocations, as with @tt{llvm-objdump
  -r} (and @tt{-r} on the
  @seclink("disasm-command-line"){command line}); by
  default, they are left out, since the expressions in
  relocated fields usually say as much. The
  @rhombus(aliases) and
  @rhombus(syntax) are passed on to the instruction-set
  library (as by @rhombus(aarch64.Instruction.to_string) and
  @rhombus(x86.Instruction.to_string)), so that
  @rhombus(aliases) determines whether instructions print as
  their preferred aliases, and @rhombus(syntax) determines
  whether x86 instructions print in AT&T or Intel syntax
  (and is ignored for AArch64). If @rhombus(raw_bytes) is
  false, lines leave out the bytes of instructions and data.
  If @rhombus(symbolize) is false, relocated fields print as
  the values in place, as they do in @tt{llvm-objdump},
  rather than as expressions.

  Instructions print in their readable form (i.e., with
  @rhombus(~exact: #false)), so the text is @italic{not}
  meant to be reassembled; for that, use
  @rhombus(disasm.Listing.to_assembly).

  @examples(
    ~eval: disasm_eval
    ~repl:
      print(listing.to_string(~symbolize: #false, ~relocations: #true))
      print(listing.to_string(~raw_bytes: #false))
  )
}

@//=============================================================================
@section(~tag: "disasm-assembly"){Assembly}

The assembly of a listing is meant to be assembled by LLVM's
assembler (as @tt{llvm-mc -filetype=obj}, for the listing's
@rhombus(disasm.Listing.triple)) into an object that is the
same as the original, as far as the parts of an object that
assembly expresses go: its sections with contents should
come back byte for byte, with the same relocations (by
offset, type, symbol, and addend), whether instructions are
printed with or without aliases, and in either x86 syntax.
More specifically, the assembly reproduces:
@itemlist(
  @item{every section with contents, in the object's order,
  with a @tt{.section} directive for its flags, type, entry
  size, section group, and linked-to section (for ELF, with
  a @tt{unique} ID where several sections share a name, or
  where a section shares the name of one that LLVM's
  assembler defines itself, such as @tt{.data}, but not its
  type or flags), or for its segment, type, and attributes
  (for Mach-O), followed by a @tt{.p2align} for its
  alignment;},

  @item{every symbol, defined with a label in its place (or,
  for an undefined, absolute, or common symbol, after the
  sections) and with directives for its attributes:
  @tt{.globl}, @tt{.weak}, @tt{.hidden} (and the other
  visibilities), @tt{.type}, @tt{.size}, and
  @tt{.variant_pcs} for ELF, and @tt{.globl},
  @tt{.private_extern}, @tt{.weak_definition},
  @tt{.weak_reference}, @tt{.no_dead_strip},
  @tt{.alt_entry}, @tt{.cold}, and so on for Mach-O (with
  @tt{.desc} for any other bits of its description);},

  @item{every instruction, printed exactly (i.e., with
  @rhombus(~exact: #true)), so that it assembles to the same
  bytes, with expressions in place of relocated fields, and
  with labels in place of PC-relative targets (a local ELF
  symbol or a symbol of raw code at the target if there is
  one, and otherwise a synthesized label, such as
  @tt{.Ldis1_118} at offset @tt{0x118} of section
  @rhombus(1), or @tt{Ldis1_118} for Mach-O; or, for a
  target outside raw code, an offset from the nearest symbol
  before it, as described in @secref("disasm-raw"); or, in
  an x86-64 Mach-O object, for a target with a symbol
  between it and the instruction, for which LLVM's assembler
  would make a relocation, an offset from the instruction's
  own label);},

  @item{data as @tt{.byte} directives, except where a
  relocation applies, which becomes a directive such as
  @tt{.xword}, @tt{.quad}, or @tt{.long} with an expression
  that reproduces the relocation (such as
  @tt{.long .text-.+0x1c} or @tt{.quad _ext_fn}); and},

  @item{the object's @tt{.llvm_addrsig} section (as
  @tt{.addrsig_sym} directives), its source file name (as
  @tt{.file}), and, for Mach-O, its build version (with the
  SDK's, if the platform is one that LLVM's assembler
  accepts) and its @tt{MH_SUBSECTIONS_VIA_SYMBOLS} flag.})

A relocation that has no symbolic form in LLVM's syntax,
because its type has none (such as
@tt{R_AARCH64_TLSDESC_CALL}, which merely marks a call),
because LLVM's assembler would do something else with the
expression there (such as choosing @tt{R_X86_64_PLT32}
instead of @tt{R_X86_64_PC32} for a call, making a @tt{movz}
for a signed thread-local offset a @tt{movn}, or resolving a
reference to a local symbol in the same section), or because
its instruction can be printed exactly only as bytes, is
reproduced with a @tt{.reloc} directive in an ELF object;
similarly, the relocations of an
@tt{.llvm.call-graph-profile} section are reproduced with
@tt{.reloc} directives, rather than as @tt{.cg_profile}
directives.

A relocation against a named local symbol (rather than
against a section symbol) also needs care, since LLVM's
assembler makes most relocations against a local symbol
against the symbol's section instead, with the symbol's
offset added to the addend; so an expression that names
the symbol would not reproduce the relocation. LLVM's
assembler keeps the symbol only in particular cases, which
the assembly therefore mirrors: when the symbol is an
indirect function (@tt{STT_GNU_IFUNC}), when it is in a TLS
section, when it is in a mergeable section
(@tt{SHF_MERGE}) and the addend is not zero (or the type is
@tt{R_386_GOTOFF}, whatever the addend), and when the
expression's specifier is one whose relocations need a
symbol: @tt{GOT}, @tt{PLT}, or @tt{GOTPCREL} for x86, and
those of the GOT and of TLS offsets (such as
@tt{:got_lo12:} and @tt{:tprel_lo12:}) for AArch64. In
those cases, the relocated field has its expression as
usual; in all others, the relocation is reproduced with a
@tt{.reloc} directive, and the field with the value in
place. Clang's objects have only the former kind of
relocation against local symbols (such as the
@tt{R_386_GOTOFF} references to constants in 32-bit
position-independent code), since LLVM made them; objects
from GNU's assembler, which keeps local symbols in many
more relocations (such as those of calls to static
functions in other sections), have both kinds.

@margin_note{LLVM's assembler can be told to keep local
symbols in relocations, with @tt{llvm-mc
-reloc-section-sym=internal}, but the assembly does not
assume that option, and is meant for the assembler's
defaults.}

Names are never demangled in assembly, since assembly must
name the symbols that the object actually defines and refers
to; a name that is not a valid identifier in assembly is
quoted instead, as is one that the assembler would take for
something else: for AArch64, that of a register, or of a
shift or extension (such as @tt{lsl}); and for x86 in Intel
syntax, that of a register, or a keyword (such as
@tt{offset}, @tt{byte}, or @tt{and}). For x86 in Intel
syntax, the assembly begins with
@tt{.intel_syntax noprefix}.

The following are known not to round-trip:
@itemlist(
  @item{Anything about an object that its sections, symbols,
  and relocations do not determine, such as the order of
  its symbols and strings, and its file layout.},

  @item{In ELF, a second local symbol with the same name as
  another in the same object, which assembly cannot define;
  a local symbol whose name starts with @tt{.L}, which the
  assembler leaves out of the symbol table; a symbol beyond
  the end of its section; the entry size of a section
  without the @tt{SHF_MERGE} flag (such as GCC's
  @tt{.init_array}); and the section symbol of a relocation
  that needs a @tt{.reloc} directive, if its section needs a
  @tt{unique} ID or is compressed, since the directive can
  only name a label at the section's start instead.},

  @item{An AArch64 @tt{movprfx} before an instruction that
  cannot have one (as when data is decoded as code), which
  LLVM's assembler rejects.},

  @item{In Mach-O, the @tt{LC_DATA_IN_CODE} entries (i.e.,
  @tt{.data_region} directives) and linker optimization
  hints (@tt{.loh} directives), neither of which affects
  code or relocations; any relocation without a symbolic
  form, which is reproduced only as a comment, since LLVM's
  assembler has no @tt{.reloc} directive for Mach-O; and an
  indirect symbol of a symbol-pointer or stub section that
  is absolute, or that is local without a local symbol at
  the address in its entry; and a local symbol whose name
  starts with @tt{L}, which the assembler leaves out of the
  symbol table, or is like @tt{ltmp0}, which is taken for
  one that the assembler makes itself.})

For 32-bit x86, a Mach-O object's relocations refer to
addresses as well as to symbols and sections: a scattered
@tt{GENERIC_RELOC_VANILLA} refers to an address plus an
offset, and a @tt{GENERIC_RELOC_SECTDIFF} or
@tt{GENERIC_RELOC_LOCAL_SECTDIFF} (with the
@tt{GENERIC_RELOC_PAIR} that follows it) to the difference
of two addresses, as in the references of
position-independent code to its PIC base. LLVM's
assembler chooses among these forms by the expression's
symbols, so the assembly names each address with a symbol
that leads it to the same form, where there is one (a
symbol defined there that is not a weak definition, and
that is external for @tt{GENERIC_RELOC_SECTDIFF} and not
external for @tt{GENERIC_RELOC_LOCAL_SECTDIFF}), and
otherwise with a label, as in @tt{movl
_counter-Ldis0_b(%ecx), %eax}. The entries of a section of
symbol pointers (such as @tt{__IMPORT,__pointers}) or of
stubs, for any architecture, are each preceded by their
@tt{.indirect_symbol} directive.

@margin_note{An x86 instruction that can be printed exactly
only as bytes loses its symbolic operand, even though LLVM's
assembler would reproduce it from another spelling; this
happens with 32-bit position-independent code, for instance,
whose @tt{addl $_GLOBAL_OFFSET_TABLE_+k, %eax} has the
longer of the two encodings of an @tt{addl} to
@tt{%eax}. The bytes and the @tt{.reloc} directive still
reproduce the instruction and its relocation, however.}

@doc(
  method (listing :: disasm.Listing).to_assembly(
    ~aliases: aliases :: Any.to_boolean = #true,
    ~syntax: syntax :: Any.of(#'att, #'intel) = #'att,
  ) :: String
){
  Renders all of the sections of @rhombus(listing) as
  assembly, as described above, with instructions printed
  as their preferred aliases if @rhombus(aliases) is true,
  and with x86 instructions printed in the given
  @rhombus(syntax) (which is ignored for AArch64).
}

@//=============================================================================
@section(~tag: "disasm-demangling"){Demangling}

A @deftech{demangler} is a function that receives a name,
as an @rhombus(ImmutableBytes, ~annot) exactly as an object
has it, and returns the string to show in its place, or
@rhombus(#false) (or any other non-string) to show the name
as it is (decoded as UTF-8). A listing's demangler applies
to every name in its text: those of labels, of symbols in
expressions, of the labels in comments, and of the symbols
in relocation lines. It is called at most once for each name
in each rendering, so it need not be fast, but it should be
deterministic.

A demangler never applies to assembly, which must name the
symbols that an object actually defines and refers to;
moreover, a demangled C++ name (such as
@tt{shapes::total_area(shapes::Shape const* const*, int)})
is neither the name of any symbol nor, usually, a valid
identifier in assembly.

The names of a Mach-O object have the leading underscore of
the platform's C symbols (as in @tt{__Z7checkedi} for
@tt{checked(int)}), so a demangler for Mach-O must expect
it; @tt{llvm-cxxfilt}, for example, needs the @tt{-_} flag
to remove it.

@examples(
  ~eval: disasm_eval
  ~defn:
    def demangled = {
      #"_ZN4math6squareEi": "math::square(int)",
      #"_Z4mainv": "main()"}
    fun demangle(name :: ImmutableBytes):
      demangled.get(name, #false)
    def mangled:
      disasm.disassemble_bytes(
        #"\x00\x7C\x00\x1B" // mul w0, w0, w0
          ++ #"\xC0\x03\x5F\xD6" // ret
          ++ #"\xE0\x00\x80\x52" // mov w0, #0x7
          ++ #"\xFD\xFF\xFF\x17", // b 0x0
        ~arch: #'aarch64,
        ~symbols: {"_ZN4math6squareEi": 0, "_Z4mainv": 8},
        ~demangle: demangle)
  ~repl:
    print(mangled.to_string())
    print(mangled.to_assembly())
)

@doc(
  fun disasm.filter_demangler(
    program :: Path || String,
    args :: List.of(String),
    names :: List.of(Bytes),
  ) :: Function.of_arity(1)
){
  Returns a @tech{demangler} for @rhombus(names) whose
  results come from a filter program, such as @tt{c++filt}
  or @tt{llvm-cxxfilt}, which it runs once, immediately,
  with @rhombus(args) as its arguments: it writes
  @rhombus(names) to the program's standard input, one per
  line, and reads the results from its standard output, one
  per line. The @rhombus(program) is a path, or a string
  that is either a path (if it contains a @litchar{/}) or
  the name of an executable to find in the directories of
  the @tt{PATH} environment variable.

  The demangler returns the result for a name in
  @rhombus(names), unless the program left it unchanged, in
  which case it returns @rhombus(#false), just as it does
  for any name that is not in @rhombus(names). A name that
  contains a newline or a carriage return is not given to
  the program at all.

  It is an error for @rhombus(program) not to be found, or
  for it not to exit successfully; whatever it writes to its
  standard error is discarded. Nothing checks, however, that
  the program writes exactly one line for each name, as a
  demangler would; with a filter that does not, names and
  results do not correspond.

  @rhombusblock(
    def listing = disasm.disassemble(obj)
    def demangle:
      disasm.filter_demangler(
        "llvm-cxxfilt",
        if obj is_a macho.Object | ["-_"] | [],
        listing.names)
    print(listing.with_demangle(demangle).to_string())
  )
}

@//=============================================================================
@section(~tag: "disasm-model"){Listing Contents}

A listing records where things are as a section's
@rhombus(disasm.Section.index) and an offset in the section,
since an ELF object's sections are all at address
@rhombus(0); the index is that of the section in
@rhombus(elf.Object.sections) or
@rhombus(macho.Object.sections) (or @rhombus(0), for raw
code). Names are byte strings as the object has them,
without demangling or quoting, which the renderings apply as
they print.

@doc(
  class disasm.Section(
    ~index: index :: Nat,
    ~name: name :: ImmutableBytes,
    ~segment: segment :: maybe(ImmutableBytes) = #false,
    ~address: address :: Nat = 0,
    ~size: size :: Nat,
    ~code: code :: Boolean,
    ~zero_fill: zero_fill :: Boolean = #false,
    ~lines: lines :: List.of(disasm.Line) = [],
    ~relocations: relocations :: List.of(disasm.Relocation) = [],
  )
  property (sec :: disasm.Section).full_name :: ImmutableBytes
){
  A section with contents, which is the section at
  @rhombus(index) in the object, and whose name is
  @rhombus(name). The @rhombus(segment) is the name of its
  segment, for Mach-O, and @rhombus(#false) otherwise. The
  @rhombus(address) and @rhombus(size) are its address
  (which is @rhombus(0) for a typical ELF section) and its
  size in bytes. The @rhombus(code) field is @rhombus(#true)
  for a @tech{code section}, and @rhombus(zero_fill) is
  @rhombus(#true) for a section that has a size but no
  contents (an @rhombus(elf.NoBitsSection, ~class) or a
  @rhombus(macho.ZeroFillSection, ~class)).

  The @rhombus(lines) are the @tech{lines} of the section,
  in order of offset, where the instructions and data cover
  all of its bytes, and each label precedes the line at its
  offset. The @rhombus(relocations) are all of the
  relocations of the section, sorted by offset; each one is
  also attached to the line whose bytes it applies to.

  The @rhombus(disasm.Section.full_name) property is the
  section's name as tools print it: the segment's name and
  the section's name with a comma between them (as in
  @tt{__TEXT,__text}) for Mach-O, and just the
  @rhombus(name) otherwise.
}

@doc(
  class disasm.Line(
    ~offset: offset :: Nat,
    ~address: address :: Nat,
  ):
    nonfinal
){
  A @tech{line} of a section, at @rhombus(offset) from the
  start of the section, and therefore at @rhombus(address)
  (which is the section's address plus @rhombus(offset)).
  Every line is a @rhombus(disasm.Label, ~class),
  @rhombus(disasm.Code, ~class), or
  @rhombus(disasm.Data, ~class), whose constructors take an
  @rhombus(~offset) and an @rhombus(~address) along with
  their own fields.
}

@doc(
  class disasm.Label(
    ~name: name :: ImmutableBytes,
    ~symbol: symbol :: Any = #false,
  ):
    extends disasm.Line
){
  A symbol's label, which takes up no bytes. The
  @rhombus(symbol) is the symbol named @rhombus(name) as the
  object has it (an @rhombus(elf.Symbol, ~class) or a
  @rhombus(macho.Symbol, ~class)), or @rhombus(#false) for a
  symbol of raw code.
}

@doc(
  class disasm.Code(
    ~instruction: instruction :: Any,
    ~relocations: relocations :: List.of(disasm.Relocation) = [],
    ~refs: refs :: List.of(disasm.Ref) = [],
    ~target: target :: maybe(disasm.Location) = #false,
  ):
    extends disasm.Line
){
  An instruction, which is an
  @rhombus(aarch64.Instruction, ~class) or an
  @rhombus(x86.Instruction, ~class) as decoded at the line's
  address (and therefore @italic{without} symbolization,
  which the renderings apply as they print, with
  @rhombus(aarch64.Instruction.symbolize) or
  @rhombus(x86.Instruction.symbolize)).

  The @rhombus(relocations) are those that apply to the
  instruction's bytes, in order of offset, and the
  @rhombus(refs) are the replacements of its fields, one for
  each relocation that has a symbolic form. A relocation
  with no @rhombus(disasm.Ref, ~class) is one whose type has
  no symbolic form in LLVM's syntax (such as
  @tt{R_AARCH64_TLSDESC_CALL}), or one that does not fit its
  instruction (such as a branch relocation on an
  instruction that is not a branch).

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
  class disasm.Data(
    ~size: size :: Nat,
    ~bytes: bytes :: maybe(ImmutableBytes) = #false,
    ~relocations: relocations :: List.of(disasm.Relocation) = [],
  ):
    extends disasm.Line
){
  Bytes that are not instructions, of which there are
  @rhombus(size): the @rhombus(bytes) themselves, or
  @rhombus(#false) in a zero-fill section. In a
  @tech{code section}, data lines hold the ranges that the
  object marks as data, and bytes that do not make up a
  whole instruction; in any other section, they hold all of
  the section's bytes, split at its labels. The
  @rhombus(relocations) are those that apply to the bytes,
  in order of offset.
}

@doc(
  class disasm.Relocation(
    ~offset: offset :: Nat,
    ~size: size :: Nat,
    ~type: type :: Int,
    ~type_name: type_name :: String,
    ~symbol: symbol :: maybe(ImmutableBytes) = #false,
    ~section: section :: maybe(Nat) = #false,
    ~addend: addend :: Int = 0,
    ~pc_relative: pc_relative :: Boolean = #false,
    ~minus: minus :: maybe(ImmutableBytes) = #false,
    ~address: address :: maybe(Nat) = #false,
    ~minus_address: minus_address :: maybe(Nat) = #false,
  )
){
  A relocation of an ELF or Mach-O object, in a form common
  to both, which applies to the @rhombus(size) bytes at
  @rhombus(offset) in its section (not in its line).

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
  section, whose index is then the @rhombus(section). For a
  Mach-O scattered relocation (of 32-bit x86), which refers
  to an address instead, the @rhombus(address) is that
  address (the relocation's @tt{r_value}), and the
  @rhombus(symbol) and @rhombus(section) are those of the
  section that holds it. The @rhombus(symbol) is
  @rhombus(#false) for a relocation without a symbol.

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
  class disasm.Ref(
    ~field: field :: maybe(Nat) = #false,
    ~expr: expr :: disasm.Expr,
    ~relocation: relocation :: maybe(disasm.Relocation) = #false,
  )
){
  The replacement of an instruction's field by an
  expression, @rhombus(expr), which expresses
  @rhombus(relocation).

  The @rhombus(field) is @rhombus(#false) for AArch64, whose
  instructions have at most one @tech{relocatable value},
  and for x86, it is the offset of the field in the
  instruction (as in @rhombus(x86.Field, ~class)), which is
  also the offset of the relocation from the instruction's
  start.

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
  class disasm.Expr(
    ~symbol: symbol :: ImmutableBytes || disasm.Location,
    ~addend: addend :: Int = 0,
    ~specifier: specifier :: maybe(String) = #false,
    ~minus: minus :: maybe(
      ImmutableBytes || disasm.Location || Any.of(#'here)) = #false,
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
  PC-relative data relocation. The renderings spell an
  expression as LLVM does for the object's format and
  architecture: as @tt{:lo12:foo+0x8} for ELF AArch64, as
  @tt{_foo+0x8@"@"PAGEOFF} for Mach-O arm64, and as
  @tt{foo@"@"GOTPCREL+0x8} for x86, with @tt{.} for
  @rhombus(#'here). A location is spelled with a label (or,
  for ELF, as the section's name plus an offset), as
  described in @secref("disasm-text") and
  @secref("disasm-assembly").
}

@doc(
  class disasm.Location(section :: Nat, offset :: Int)
){
  A position at @rhombus(offset) in the section whose
  @rhombus(disasm.Section.index) is @rhombus(section), which
  may lie outside the section (before its start, if
  @rhombus(offset) is negative, or after its end), as the
  target of a branch out of raw code does.
}

@//=============================================================================
@section(~tag: "disasm-command-line"){Command Line}

The library includes a small @tt{objdump}, which prints the
listing of an ELF or Mach-O object file (as distinguished by
its first bytes) to its standard output, as text (by
default) or as assembly:

@verbatim(~indent: 2){
racket -l- rhobin/disasm @italic{flag} ... @italic{file}
}

The flags are:
@itemlist(
  @item{@tt{-r} or @tt{--reloc}: show the relocations of
  each line in the text, as by
  @rhombus(~relocations: #true);},

  @item{@tt{--no-aliases}: print instructions without their
  preferred aliases, as by @rhombus(~aliases: #false);},

  @item{@tt{--intel}: print x86 instructions in Intel
  syntax, as by @rhombus(~syntax: #'intel);},

  @item{@tt{--no-show-raw-insn}: leave the bytes of
  instructions and data out of the text, as by
  @rhombus(~raw_bytes: #false);},

  @item{@tt{-S} or @tt{--assembly}: print assembly instead
  of text, as by @rhombus(disasm.Listing.to_assembly);},

  @item{@tt{-j @italic{name}} or @tt{--section
  @italic{name}}: disassemble the sections that
  @italic{name} selects as code, as in a list given as
  @rhombus(~sections) (so that a Mach-O @italic{name} can be
  @tt{__TEXT,__text}, or just @tt{__text} for that section
  of any segment), instead of those that the object marks as
  code; it can be repeated, to name several sections;},

  @item{@tt{-C} or @tt{--demangle}: demangle names in the
  text with @tt{llvm-cxxfilt}, or with @tt{c++filt} if there
  is no @tt{llvm-cxxfilt}, as by
  @rhombus(disasm.filter_demangler) (with @tt{-_} for a
  Mach-O object); and},

  @item{@tt{--demangle-with @italic{command}}: demangle
  names in the text with @italic{command}, a program and its
  arguments, as by @rhombus(disasm.filter_demangler) (with
  exactly those arguments). The @italic{command} is split
  into words as a POSIX shell would split it, but without
  any expansions: at whitespace, except where single quotes
  enclose literal text, double quotes enclose text in which
  a backslash escapes @litchar{"}, @litchar{\},
  @litchar{$}, or @litchar{`}, or a backslash escapes the
  character after it. It is an error for a quote to be
  unterminated, or for the command to have no words.})

For example, the following disassembles an object (with
relocations, and with names demangled by @tt{llvm-cxxfilt}),
disassembles it again with names demangled by another
filter (whose path has a space in it), and then reassembles
it into another object with the same code and relocations:

@verbatim(~indent: 2){
racket -l- rhobin/disasm -r -C prog.o
racket -l- rhobin/disasm --demangle-with "'/opt/my tools/demangle' -v" prog.o
racket -l- rhobin/disasm -S prog.o > prog.s
llvm-mc -triple=x86_64-linux-gnu -filetype=obj prog.s -o prog2.o
}
