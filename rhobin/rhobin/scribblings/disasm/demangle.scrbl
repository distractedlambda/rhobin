#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/demangle open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@(def disasm_eval = make_rhombus_eval())

@examples(
  ~eval: disasm_eval
  ~hidden:
    import:
      rhobin/disasm/decode open
      rhobin/disasm/text open
)

@title(~tag: "disasm-demangling"){Demangling}

@docmodule(~open, rhobin/disasm/demangle)

A @deftech{demangler} is a function that receives a name,
as an @rhombus(ImmutableBytes, ~annot) exactly as an object
has it, and returns the string to show in its place, or
@rhombus(#false) (or any other non-string) to show the name
as it is (decoded as UTF-8). The demangler of a
@rhombus(ListingPrinter, ~class) applies to every name in
the text: those of labels, of symbols in expressions, of the
labels in comments, and of the symbols in relocation lines.
A printer calls it at most once for each name, so it need
not be fast, but it should be deterministic.

There is no demangling for an
@rhombus(AssemblyPrinter, ~class), since assembly must name
the symbols that an object actually defines and refers to;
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
  ~repl:
    disassemble_raw(
      #"\x00\x7C\x00\x1B" // mul w0, w0, w0
        ++ #"\xC0\x03\x5F\xD6" // ret
        ++ #"\xE0\x00\x80\x52" // mov w0, #0x7
        ++ #"\xFD\xFF\xFF\x17", // b 0x0
      ListingPrinter(Port.Output.current(), ~demangle: demangle),
      ~arch: #'aarch64,
      ~symbols: {"_ZN4math6squareEi": 0, "_Z4mainv": 8})
)

@doc(
  fun filter_demangler(
    program :: Path || String,
    args :: List.of(String),
    names :: List.of(Bytes)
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

  Since the names must be known in advance, an object is
  disassembled twice: to collect them, and to print it.

  @rhombusblock(
    def names = disassemble(bstr, NameCollector())
    disassemble(
      bstr,
      ListingPrinter(
        Port.Output.current(),
        ~demangle: filter_demangler("llvm-cxxfilt", [], names)))
  )
}

@doc(
  class NameCollector():
    extends ListingVisitor
){
  A @tech(~key: "disassembly visitor"){visitor} whose
  @rhombus(ListingVisitor.finish) method returns the names
  that a @rhombus(ListingPrinter, ~class) can show, as a
  list of @rhombus(ImmutableBytes, ~annot): those of labels,
  those of the symbols of relocations (which, for a
  section-relative relocation, is the name of a section, and
  which include the subtracted symbols of Mach-O relocation
  pairs), and, for raw code, those of the symbols that name
  targets outside the code. Each name appears once, where it
  first appears in the @tech{lines} of the sections (in
  order), with a label's name before the names of the
  relocations of the line that follows it.
}
