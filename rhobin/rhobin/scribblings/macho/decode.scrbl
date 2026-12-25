#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/decode open
      rhobin/macho/visitor open
      rhombus open)

@title(~tag: "macho-decoding"){Decoding}

@docmodule(~open, rhobin/macho/decode)

@doc(
  fun decode(
    source :: Bytes || Port.Input,
    visitor :: ObjectVisitor
  )
){
  Decodes an object file, visits its object with the
  @rhombus(visitor), and returns the result of the visitor's
  @rhombus(ObjectVisitor.finish). The file is either
  @rhombus(source) itself or read from it, until an
  end-of-file.

  With an @rhombus(ObjectBuilder, ~class), this copies the
  object. See @secref("macho-guide-reading") for examples
  with other visitors, and @secref("macho-order") for the
  order in which things are visited.

  If @rhombus(ObjectVisitor.relocations) returns
  @rhombus(#false) for a section, as it does by default, the
  section's relocations are skipped. They are then not
  checked, other than to be within the file.

  Decoding fails with an error if the input is not a
  well-formed Mach-O relocatable object file; for instance,
  if
  @itemlist(
    @item{a load command's size is wrong for its type;},

    @item{a reference to a section, symbol, or string is out
    of range; or},

    @item{the ranges of the dynamic symbol table do not
    match the kinds of the symbols (see
    @rhombus(ObjectVisitor.dynamic_symbol_table)).})

  The @rhombus(visitor) may have visited other parts by the
  time the decoder reaches a malformed one. An
  @rhombus(ObjectBuilder, ~class), however, writes nothing
  before its @rhombus(ObjectVisitor.finish) method is
  called.
}

@//=============================================================================
@section(~tag: "macho-normalization"){What Decoding Preserves}

Decoding an object with an @rhombus(ObjectBuilder, ~class)
preserves everything that a visitor visits, which includes
the contents of all sections, but @italic{not} necessarily
the layout of the file: offsets and padding may change, as
may the order of strings in the string table. For objects
that LLVM produced, however, the result is typically
identical to the original file. Copying a copy reproduces it
exactly.

Decoding drops these fields without an error:
@itemlist(
  @item{the address, size, and file range of a segment,
  which a builder computes;},

  @item{@tt{reserved1} of a section whose type does not use
  the indirect symbol table;},

  @item{@tt{reserved2} of a zero-fill section; and},

  @item{@tt{reserved3} of a 64-bit section, and
  @tt{reserved} of a 64-bit header.})

@//=============================================================================
@section(~tag: "macho-unsupported"){Unsupported Features}

Decoding fails with an error for
@itemlist(
  @item{files other than relocatable objects, such as
  executables, dynamic libraries, and universal binaries;
  and},

  @item{objects whose dynamic symbol table has a nonempty
  table of contents, module table, external reference table,
  or external or local relocation table, all of which are
  empty in relocatable objects.})

Load commands that refer to other parts of the file are
supported only if this library interprets them. The contents
of others (such as @tt{LC_NOTE}) are raw bytes, so the
offsets in them are not adjusted when the layout of the file
changes.
