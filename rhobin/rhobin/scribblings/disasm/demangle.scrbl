#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/demangle open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@title(~tag: "disasm-demangling"){Demangling}

@docmodule(~open, rhobin/disasm/demangle)

A @deftech{demangler} is a function that receives a name, as
an @rhombus(ImmutableBytes, ~annot) exactly as an object has
it. It returns the string to show in place of the name, or
@rhombus(#false) (or anything else that is not a string) to
show the name as it is, decoded as UTF-8.

The demangler of a @rhombus(ListingPrinter, ~class) applies
to the names of labels, wherever they appear, and to those
of the symbols in expressions and in the lines of
relocations. A printer calls it at most once for each name,
so it need not be fast, but it should be deterministic.

There is no demangling for an
@rhombus(AssemblyPrinter, ~class). A demangled C++ name,
such as @tt{shapes::total_area(shapes::Shape const* const*,
int)}, is neither the name of any symbol nor, usually, a
valid identifier in assembly.

The names in a Mach-O object have the leading underscore of
the platform's C symbols, as in @tt{__Z7checkedi} for
@tt{checked(int)}. A demangler for Mach-O must expect it:
@tt{llvm-cxxfilt}, for example, needs the @tt{-_} flag to
remove it.

@doc(
  fun filter_demangler(
    program :: Path || String,
    args :: List.of(String),
    names :: List.of(Bytes)
  ) :: Function.of_arity(1)
){
  Returns a @tech{demangler} for the @rhombus(names) whose
  results come from a filter program, such as @tt{c++filt}
  or @tt{llvm-cxxfilt}. See
  @secref("disasm-guide-demangling") for an example.

  The program runs once, immediately, with @rhombus(args) as
  its arguments. It receives the @rhombus(names) on its
  standard input, one per line, and writes the results to
  its standard output, one per line. A name that contains a
  newline or a carriage return is not given to it.

  The @rhombus(program) is a path, or a string that is
  either a path (if it contains a @litchar{/}) or the name
  of an executable to find in the directories of the
  @tt{PATH} environment variable.

  The demangler returns the result for a name in
  @rhombus(names). It returns @rhombus(#false) for a name
  that the program left unchanged, or that is not in
  @rhombus(names).

  It is an error for the @rhombus(program) not to be found,
  or not to exit successfully. Whatever it writes to its
  standard error is discarded.

  Nothing checks that the program writes exactly one line
  for each name, as a demangler would. If it does not, names
  and results do not correspond.
}

@doc(
  class NameCollector():
    extends ListingVisitor
){
  A @tech(~key: "disassembly visitor"){visitor} whose
  @rhombus(ListingVisitor.finish) method returns the names
  that a @rhombus(ListingPrinter, ~class) can show, as a
  list of @rhombus(ImmutableBytes, ~annot), for use with
  @rhombus(filter_demangler). These are the names of:
  @itemlist(
    @item{labels;},

    @item{the symbols of relocations, including the
    subtracted symbols of Mach-O relocation pairs, and for a
    section-relative relocation, the section; and},

    @item{for raw code, the symbols that name targets
    outside the code.})

  The names come from all sections, even though the printer
  shows only @tech{code sections}. Each name appears once,
  where it first appears in the @tech{lines} of the
  sections, in order. The name of a label comes before those
  of the line that follows it.
}
