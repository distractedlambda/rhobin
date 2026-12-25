#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/handle open
      rhobin/elf/symbol open
      rhobin/elf/visitor open
      rhombus open:
        except: Symbol)

@title(~tag: "elf-builders"){Builders}

@docmodule(~open, rhobin/elf/builder)

A builder is a @tech(~key: "ELF visitor"){visitor} that
writes the object that it visits. See
@secref("elf-guide-writing") and
@secref("elf-guide-editing") for examples.

@doc(
  class ObjectBuilder(out :: Port.Output):
    extends ObjectVisitor
    nonfinal
){
  A builder whose @rhombus(ObjectVisitor.finish) method
  writes the object to @rhombus(out) as an object file and
  flushes it. Nothing is written before then.

  The methods that visit sections and symbols return
  @tech(~key: "ELF handle"){handles} to them.
}

@doc(
  class RelocationBuilder():
    extends RelocationVisitor
    constructor ~none
){
  A visitor that adds relocations to a relocation section,
  which the @rhombus(ObjectVisitor.relocations) method of an
  @rhombus(ObjectBuilder, ~class) returns.

  Relocations can be added until the object is finished, and
  @rhombus(RelocationVisitor.finish) has no effect.
}

@//=============================================================================
@section(~tag: "elf-builder-checks"){Checks}

A builder checks its arguments as far as the format
requires. A method fails with an error if
@itemlist(
  @item{@rhombus(ObjectVisitor.set_header) has not been
  called yet;},

  @item{an argument is not a section or symbol of the same
  object, or is one of the wrong kind;},

  @item{a value does not fit in its field, which can depend
  on the object's class; or},

  @item{a name contains a NUL character.})

A call that fails adds nothing.

Finishing fails with an error if
@itemlist(
  @item{a relocation section was visited without
  @rhombus(ObjectVisitor.relocations), a section group
  without @rhombus(ObjectVisitor.set_group), or a table of
  section indices without
  @rhombus(ObjectVisitor.set_symbol_table);},

  @item{the file would be too large for the object's class;
  or},

  @item{the object has already been finished.})

@//=============================================================================
@section(~tag: "elf-builder-supplied"){What a Builder Supplies}

A builder adds the following sections to the end of the
object if they are missing, so that a compiler need not
visit them:
@itemlist(
  @item{@bold{Names of symbols.} If any symbol table has no
  string table (see
  @rhombus(ObjectVisitor.set_string_table)), a string table
  named @tt{.strtab} is added. All such symbol tables share
  it, and so do the names of sections, unless
  @rhombus(ObjectVisitor.set_section_names) chose another
  table for them.},

  @item{@bold{Names of sections.} If the names of sections
  still have no string table, and there are any, a string
  table named @tt{.shstrtab} is added.},

  @item{@bold{Section indices.} If a symbol table needs a
  table of section indices and has none (see
  @rhombus(ObjectVisitor.symbol_index_table)), one named
  @tt{.symtab_shndx} is added.})

A builder also computes the fields that follow from other
information, such as file offsets, entry sizes, and the
index of a symbol table's first non-local symbol.

@//=============================================================================
@section(~tag: "elf-builder-layout"){Layout of the File}

The file has the ELF header, the contents of each section in
order (aligned as specified), and then the section headers.
If the number of sections or the index of the section-name
table is too large for the ELF header, the file uses ELF's
extended section numbering.

In each symbol table, the symbols with @rhombus(#'local)
binding are written before all others, as ELF requires.
Otherwise, symbols keep the order in which they were added.

In a string table, each distinct name is stored only once,
and a name that is a suffix of another shares its storage.

@//=============================================================================
@section(~tag: "elf-copying"){Copying Objects}

Using @rhombus(decode) with an
@rhombus(ObjectBuilder, ~class) copies an object. The copy
preserves everything that a visitor visits, which includes
the contents of all sections, but @italic{not} the original
file's layout: offsets, padding, and the order of strings in
string tables may all change.

The result is deterministic, and copying a copy reproduces
it exactly.
