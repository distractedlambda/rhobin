#lang rhombus/scribble/manual

@(import:
    meta_label:
      ffi open
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/relocation open
      rhobin/disasm/target open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@(def disasm_eval = make_rhombus_eval())

@examples(
  ~eval: disasm_eval
  ~hidden:
    import:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/text open
)

@title(~tag: "disasm-disassembling"){Disassembling}

@docmodule(~open, rhobin/disasm/decode)

@doc(
  fun disassemble(
    source :: Bytes || Port.Input,
    visitor :: ListingVisitor,
    ~sections: sections :: maybe(
      List.of(String || Bytes) || Function.of_arity(1)) = #false
  )
){
  Disassembles an object file, which is either
  @rhombus(source) itself or read from it (until an
  end-of-file): visits the object with the
  @rhombus(visitor), in the order that
  @secref("disasm-order") describes, and returns the result
  of the visitor's @rhombus(ListingVisitor.finish) method,
  which it calls last.

  The @deftech{code sections} of the object are those that
  are decoded as instructions. Unless @rhombus(sections) is
  provided, they are the ones that the object marks as
  holding instructions: ELF sections with the
  @rhombus(#'execinstr) flag, and Mach-O sections with the
  @rhombus(#'pure_instructions) or
  @rhombus(#'some_instructions) attribute. Otherwise,
  @rhombus(sections) selects the code sections instead,
  either as a list of names (each a byte string, or a string
  that stands for its UTF-8 encoding) or as a predicate on
  names. The predicate is called once for each section that
  has contents, with the section's full name (as an
  @rhombus(ImmutableBytes, ~annot)), which for Mach-O
  includes the segment's name, as in @tt{__TEXT,__text}. A
  name in a list selects a section by its full name if it
  contains a comma, and by its plain name otherwise; so, for
  Mach-O, @rhombus("__TEXT,__const") selects only the
  @tt{__const} section of the @tt{__TEXT} segment, while
  @rhombus("__const") selects the @tt{__const} sections of
  every segment (as with @tt{llvm-objdump -j}). In either
  case, a section without contents (such as @tt{.bss}) is
  never a code section.

  The supported objects are ELF objects for AArch64, x86-64,
  and 32-bit x86, and Mach-O objects for arm64, x86-64, and
  32-bit x86. It is an error for the object to be for any
  other machine, or for the @rhombus(source) to be anything
  but an ELF or Mach-O object file. Since a malformed part
  of a file may be found only when it is decoded, the
  @rhombus(visitor) may have visited other parts by then.

  @rhombusblock(
    Closeable.let in = Port.Input.open_file("prog.o")
    disassemble(
      in,
      ListingPrinter(Port.Output.current()),
      ~sections: [".text.startup"])
  )
}

@//=============================================================================
@section(~tag: "disasm-raw"){Raw Code}

Code that is not in an object file, such as the code that a
JIT compiler has just generated (or that
@rhombusmodname(rhobin/jitlink) has loaded into memory), can
be disassembled with @rhombus(disassemble_raw), which takes
the code's bytes and address in place of an object, and the
names of whatever addresses a program knows in place of the
object's symbols. Without relocations, no field is replaced
by an expression; PC-relative targets are still named,
however, after the nearest symbol at or before them (whether
inside the code or outside it).

For example, a client of @rhombusmodname(rhobin/jitlink) can
disassemble a function where the linker loaded it, given its
@rhombus(size) (from its symbol in the object, for
instance), by copying its bytes with @rhombusmodname(ffi):

@rhombusblock(
  def entry = linker.resolve("entry")
  def code = Bytes.make(size, 0)
  memcpy(cast ~from (bytes_ptr_t) ~to (ptr_t) code, entry, size)
  disassemble_raw(
    code,
    ListingPrinter(Port.Output.current()),
    ~arch: #'aarch64,
    ~address: ptr_to_uintptr(entry),
    ~symbols: {
      "entry": ptr_to_uintptr(entry),
      "log_value": ptr_to_uintptr(linker.resolve("log_value"))})
)

@doc(
  fun disassemble_raw(
    bstr :: Bytes,
    visitor :: ListingVisitor,
    ~arch: arch :: Arch,
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~symbols: symbols :: Map.of(String || Bytes, Nat) = {}
  )
){
  Disassembles @rhombus(bstr) as code for @rhombus(arch),
  where the first byte is at @rhombus(address) (which must
  fit in 32 bits for 32-bit x86). Like
  @rhombus(disassemble), it visits the code with the
  @rhombus(visitor), and returns the result of
  @rhombus(ListingVisitor.finish).

  The code is visited as a single @tech{code section}, named
  @tt{.text}, whose address and size are those of the code.
  The @rhombus(symbols) map names (each a byte string, or a
  string that stands for its UTF-8 encoding) to addresses.
  All of them are visited, in order of address and then of
  name. Each symbol whose address is in the code (or at its
  end) has a label, and is therefore a
  @tech(~key: "boundaries"){boundary} of decoding, while the
  others serve only to name targets outside the code.

  The assembly of raw code (from an
  @rhombus(AssemblyPrinter, ~class)) also names targets by
  the symbols: as a symbol's label (such as @tt{bl helper})
  or as an offset from a symbol (such as @tt{b log+0x10}),
  where a symbol outside the code is set to its address
  relative to the code (as by @tt{.set log, . + 0xefe4}
  after the code). Since the assembler then resolves every
  target, the assembly reassembles to the same bytes,
  whatever address the code is assembled at.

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
      fun visit(visitor):
        disassemble_raw(
          code,
          visitor,
          ~arch: #'aarch64,
          ~address: 0x10000,
          ~symbols: {"entry": 0x10000, "helper": 0x10014, "log": 0x1F000})
    ~repl:
      visit(ListingPrinter(Port.Output.current()))
      visit(AssemblyPrinter(Port.Output.current()))
  )
}
