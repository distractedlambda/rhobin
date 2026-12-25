#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/target open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@title(~tag: "disasm-disassembling"){Disassembling}

@docmodule(~open, rhobin/disasm/decode)

@//=============================================================================
@section(~tag: "disasm-objects"){Object Files}

@doc(
  fun disassemble(
    source :: Bytes || Port.Input,
    visitor :: ListingVisitor,
    ~sections: sections :: maybe(
      List.of(String || Bytes) || Function.of_arity(1)) = #false
  )
){
  Disassembles an object file, visits it with the
  @rhombus(visitor), and returns the result of the visitor's
  @rhombus(ListingVisitor.finish). The file is either
  @rhombus(source) itself or read from it, until an
  end-of-file. See @secref("disasm-order") for the order in
  which things are visited.

  The object must be one of these:
  @itemlist(
    @item{an ELF object for AArch64, x86-64, or 32-bit x86;
    or},

    @item{a Mach-O object for arm64, x86-64, or 32-bit
    x86.})

  The @rhombus(sections) determine which sections are
  @tech{code sections}, whose bytes are decoded as
  instructions. A section without contents, such as
  @tt{.bss}, never is one. The argument can be:
  @itemlist(
    @item{@rhombus(#false), for those that the object marks
    as holding instructions: ELF sections with the
    @rhombus(#'execinstr) flag, and Mach-O sections with the
    @rhombus(#'pure_instructions) or
    @rhombus(#'some_instructions) attribute.},

    @item{A list of names, each a byte string, or a string
    that stands for its UTF-8 encoding. A name with a comma
    selects a Mach-O section by its full name, which
    includes its segment's: @rhombus("__TEXT,__const")
    selects only the @tt{__const} section of the @tt{__TEXT}
    segment. A name without one selects sections of any
    segment, as @tt{llvm-objdump -j} does:
    @rhombus("__const") selects all @tt{__const} sections.},

    @item{A predicate on names. It is called once for each
    visited section that has contents, with the section's
    full name as an @rhombus(ImmutableBytes, ~annot).})

  Disassembly fails with an error if the @rhombus(source) is
  not an ELF or Mach-O object file, is malformed, or is for
  another machine. The @rhombus(visitor) may have visited
  other parts by the time that a malformed one is found.
}

@//=============================================================================
@section(~tag: "disasm-raw"){Raw Code}

Code that is not in an object file, such as the code that a
JIT compiler has just generated, has no symbols or
relocations of its own. Fields of its instructions are
therefore never replaced by expressions, but PC-relative
targets still have names, if the program gives some.

@doc(
  fun disassemble_raw(
    bstr :: Bytes,
    visitor :: ListingVisitor,
    ~arch: arch :: Arch,
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~symbols: symbols :: Map.of(String || Bytes, Nat) = {}
  )
){
  Disassembles @rhombus(bstr) as code for the
  @rhombus(arch), visits it with the @rhombus(visitor), and
  returns the result of the visitor's
  @rhombus(ListingVisitor.finish). See
  @secref("disasm-guide-raw") for an example.

  The first byte is at the @rhombus(address), which must fit
  in 32 bits for @rhombus(#'x86).

  The code is visited as a single @tech{code section}, named
  @tt{.text}, whose address and size are those of the code.

  The @rhombus(symbols) map names to addresses. Each name is
  a byte string, or a string that stands for its UTF-8
  encoding. All of them are visited, in order of address and
  then of name:
  @itemlist(
    @item{A symbol whose address is in the code, or at its
    end, has a label, and is therefore a
    @tech(~key: "boundaries"){boundary} of decoding.},

    @item{Any other symbol serves only to name targets
    outside the code.})
}
