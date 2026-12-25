#lang rhombus/scribble/manual

@(import:
    meta_label:
      ffi open
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/demangle open
      rhobin/disasm/relocation open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhobin/elf/builder.ObjectBuilder
      rhombus open)

@(def disasm_eval = make_rhombus_eval())

@examples(
  ~eval: disasm_eval
  ~hidden:
    import:
      rhobin/disasm open
      rhobin/elf/builder open
)

@title(~tag: "disasm-guide"){Disassembly Guide}

This guide introduces the library by example.
@secref("disasm-reference") has the details.

@//=============================================================================
@section(~tag: "disasm-guide-printing"){Printing a Disassembly}

To print an object file as text, @rhombus(disassemble) it
with a @rhombus(ListingPrinter, ~class):

@rhombusblock(
  Closeable.let in = Port.Input.open_file("greet.o")
  disassemble(in, ListingPrinter(Port.Output.current()))
)

The object can also be a byte string. The examples in this
guide use the following one, which an
@rhombus(ObjectBuilder, ~class) makes. Its function
@tt{greet} calls @tt{puts} with the address of a message,
using three instructions with a relocation each: @tt{adrp},
@tt{add}, and @tt{b}.

@examples(
  ~eval: disasm_eval
  ~defn:
    def greet_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'aarch64)
      def text:
        b.section(
          ".text", ~flags: {#'alloc, #'execinstr}, ~alignment: 4,
          ~content: #"\x00\x00\x00\x90\x00\x00\x00\x91\x00\x00\x00\x14")
      def rodata = b.section(".rodata", ~flags: {#'alloc}, ~content: #"hello\0")
      def rela = b.relocation_section(".rela.text", ~alignment: 8)
      def symtab = b.symbol_table(".symtab", ~alignment: 8)
      b.symbol(
        symtab, "greet", ~section: text, ~size: 12,
        ~type: #'func, ~binding: #'global)
      def message:
        b.symbol(
          symtab, "message", ~section: rodata, ~size: 6,
          ~type: #'object, ~binding: #'global)
      def puts = b.symbol(symtab, "puts", ~binding: #'global)
      def rb = b.relocations(rela, symtab, text)
      def R_AARCH64_ADR_PREL_PG_HI21 = 275
      def R_AARCH64_ADD_ABS_LO12_NC = 277
      def R_AARCH64_JUMP26 = 282
      rb.relocation(0, R_AARCH64_ADR_PREL_PG_HI21, message)
      rb.relocation(4, R_AARCH64_ADD_ABS_LO12_NC, message)
      rb.relocation(8, R_AARCH64_JUMP26, puts)
      rb.finish()
      b.finish()
      out.get_bytes()
  ~repl:
    disassemble(greet_bytes, ListingPrinter(Port.Output.current()))
)

The operands of the instructions name @tt{message} and
@tt{puts}, although the fields that refer to them are zero
in the object, because the printer expresses the relocations
there. To see the fields as they are, along with the
relocations, as @tt{llvm-objdump -d -r} shows them, pass
@rhombus(~symbolize: #false) and
@rhombus(~relocations: #true). To leave out the bytes of the
instructions, pass @rhombus(~raw_bytes: #false).

@examples(
  ~eval: disasm_eval
  ~repl:
    disassemble(
      greet_bytes,
      ListingPrinter(
        Port.Output.current(),
        ~symbolize: #false,
        ~relocations: #true))
    disassemble(
      greet_bytes,
      ListingPrinter(Port.Output.current(), ~raw_bytes: #false))
)

@//=============================================================================
@section(~tag: "disasm-guide-reassembling"){Printing Assembly}

An @rhombus(AssemblyPrinter, ~class) prints the whole
object, including its data, as assembly:

@examples(
  ~eval: disasm_eval
  ~repl:
    disassemble(greet_bytes, AssemblyPrinter(Port.Output.current()))
)

LLVM's assembler turns it back into an object with the same
contents and relocations, possibly after someone has edited
it. If the assembly is in @filepath{greet.s}, the command
is:

@verbatim(~indent: 2){
llvm-mc -triple=aarch64-linux-gnu -filetype=obj greet.s -o greet2.o
}

The printer's @rhombus(AssemblyPrinter.triple) property is
the triple to use, and @secref("disasm-reassembly")
describes what is preserved.

@//=============================================================================
@section(~tag: "disasm-guide-extracting"){Extracting Information}

To analyze an object, define a subclass of
@rhombus(ListingVisitor, ~class) that overrides the methods
for the parts that matter, and pass an instance to
@rhombus(disassemble). Whatever a method returns for a
section or symbol is passed back wherever something refers
to that.

For example, the following visitor finds the calls in
AArch64 code. Its methods represent each section by whether
it is code, and each symbol by its name. Its
@rhombus(lines, ~datum) method, which receives what stands
for a section, returns a visitor for the lines of a code
section, and @rhombus(#false) to skip any other. That
visitor keeps track of the last label, and takes the callee
of a branch from the @rhombus(Ref, ~class) that expresses
its relocation.

@examples(
  ~eval: disasm_eval
  ~defn:
    class CallFinder(found :: MutableList):
      extends SectionVisitor
      field caller: #false
      override method label(offset, address, symbol):
        caller := symbol
      override method aarch64_instruction(
        offset, address, word, opcode, operands, quirk,
        relocations, refs, target,
      ):
        when opcode == #'bl || opcode == #'b
        | for (ref in refs):
            found.add([caller, ref.expr.symbol])
    class CallLister():
      extends ListingVisitor
      field found :: MutableList: MutableList()
      override method section(name, ~code: code, ~& options):
        code
      override method symbol(name, ~& options): name
      override method lines(section):
        section && CallFinder(found)
      override method finish(): found.snapshot()
  ~repl:
    disassemble(greet_bytes, CallLister())
)

This works for ELF and Mach-O objects alike, since the
visitor overrides only methods that are common to all
formats (see @secref("disasm-visitor-formats")).

@//=============================================================================
@section(~tag: "disasm-guide-raw"){Disassembling Raw Code}

Code that is not in an object file can be disassembled with
@rhombus(disassemble_raw), which takes the code's bytes,
architecture, and address. In place of an object's symbols,
it takes a map from names to addresses, which can be inside
the code or outside it.

The following code has two functions, @tt{entry} and
@tt{helper}. The former calls the latter, and ends with a
jump to @tt{log}, which is elsewhere:

@examples(
  ~eval: disasm_eval
  ~defn:
    def code:
      #"\xFD\x7B\xBF\xA9\xFD\x03\x00\x91\x03\x00\x00\x94"
        ++ #"\xFD\x7B\xC1\xA8\x00\x3C\x00\x14"
        ++ #"\x00\x05\x80\x52\xC0\x03\x5F\xD6"
    fun visit_code(visitor):
      disassemble_raw(
        code,
        visitor,
        ~arch: #'aarch64,
        ~address: 0x10000,
        ~symbols: {"entry": 0x10000, "helper": 0x10014, "log": 0x1F000})
  ~repl:
    visit_code(ListingPrinter(Port.Output.current()))
    visit_code(AssemblyPrinter(Port.Output.current()))
)

A client of @rhombusmodname(rhobin/jitlink) can disassemble
a function where the linker loaded it, by copying its bytes
with @rhombusmodname(ffi). Here, the @rhombus(size, ~datum)
of the function might come from its symbol in the object:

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

@//=============================================================================
@section(~tag: "disasm-guide-demangling"){Demangling Names}

A @rhombus(ListingPrinter, ~class) can show other names than
those in the object, by means of a function from names to
strings. The following function looks them up in a map, and
leaves any others as they are. It is applied to raw code in
which @tt{main()} jumps to @tt{math::square(int)}:

@examples(
  ~eval: disasm_eval
  ~defn:
    def demangled = {
      #"_ZN4math6squareEi": "math::square(int)",
      #"_Z4mainv": "main()"}
    fun demangle(name :: ImmutableBytes):
      demangled.get(name, #false)
  ~repl:
    disassemble_raw(
      #"\x00\x7C\x00\x1B\xC0\x03\x5F\xD6\xE0\x00\x80\x52\xFD\xFF\xFF\x17",
      ListingPrinter(Port.Output.current(), ~demangle: demangle),
      ~arch: #'aarch64,
      ~symbols: {"_ZN4math6squareEi": 0, "_Z4mainv": 8})
)

Usually, a program such as @tt{llvm-cxxfilt} does the
demangling. Since running it once for all names is much
faster than once for each, disassemble the object twice:
first with a @rhombus(NameCollector, ~class), to find the
names, and then with a printer, whose function comes from
@rhombus(filter_demangler):

@rhombusblock(
  def names = disassemble(bstr, NameCollector())
  disassemble(
    bstr,
    ListingPrinter(
      Port.Output.current(),
      ~demangle: filter_demangler("llvm-cxxfilt", [], names)))
)
