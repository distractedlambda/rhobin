#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/handle open
      rhobin/elf/header open
      rhobin/elf/visitor open
      rhombus open:
        except: Symbol)

@title(~tag: "elf-visitors"){Visitor Conventions}

A @deftech(~key: "ELF visitor"){visitor} is an instance of
@rhombus(ObjectVisitor, ~class), whose methods visit the
parts of an object. The relocations of each section are
visited by a @rhombus(RelocationVisitor, ~class), which
@rhombus(ObjectVisitor.relocations) returns.

This section describes what all of their methods have in
common. See @secref("elf-guide-reading") for an example of a
visitor.

@//=============================================================================
@section(~tag: "elf-visitor-results"){Results}

By default, every method does nothing and returns
@rhombus(#false), except that the @rhombus(finish, ~datum)
methods return @rhombus(#void). A subclass needs to override
only the ones that matter to it.

What a method returns for a section or symbol stands for it,
and is passed back wherever something refers to it. For
example, the result of @rhombus(ObjectVisitor.section) for a
@tt{.text} section is what @rhombus(ObjectVisitor.symbol)
later receives as the @rhombus(~section) of a symbol that is
defined there.

The results of other methods are ignored, other than those
of @rhombus(ObjectVisitor.relocations) and
@rhombus(ObjectVisitor.finish).

Each visitor chooses its own representation. For a builder,
it is a @tech(~key: "ELF handle"){handle}. For a visitor
that has no use for sections or symbols, it can be
@rhombus(#false) for everything.

@//=============================================================================
@section(~tag: "elf-visitor-checks"){Annotations and Requirements}

The annotation of a method's argument is what an
@rhombus(ObjectBuilder, ~class) requires, and what
@rhombus(decode) passes. The methods of
@rhombus(ObjectVisitor, ~class) and
@rhombus(RelocationVisitor, ~class) themselves accept
anything.

The exceptions are the annotations
@rhombus(Section, ~annot) and @rhombus(Symbol, ~annot),
which are for arguments that other methods returned. A
builder requires them, but another visitor receives whatever
it chose to return.

Where the description of a method says that something
``must'' hold, a builder fails with an error if it does not,
and other visitors check nothing.

@//=============================================================================
@section(~tag: "elf-order"){Order}

A section or symbol is visited before whatever refers to it.
Since sections can refer to each other in any order, all of
them are visited first, and their references later, by other
methods.

More specifically, @rhombus(decode) visits the parts of an
object in this order:
@itemlist(
  ~style: #'ordered,
  @item{the header, with
  @rhombus(ObjectVisitor.set_header);},

  @item{all sections, in the order of the file, each with
  the method for its kind;},

  @item{the references between sections, with
  @rhombus(ObjectVisitor.set_section_names),
  @rhombus(ObjectVisitor.set_link),
  @rhombus(ObjectVisitor.set_string_table), and
  @rhombus(ObjectVisitor.set_symbol_table);},

  @item{the symbols of each symbol table, in order, with
  @rhombus(ObjectVisitor.symbol);},

  @item{the contents of section groups, with
  @rhombus(ObjectVisitor.set_group);},

  @item{the relocations of each relocation section, with
  @rhombus(ObjectVisitor.relocations) and the methods of the
  @rhombus(RelocationVisitor, ~class) that it returns; and},

  @item{the end, with @rhombus(ObjectVisitor.finish).})

The ``null'' section and symbols, which come first in an ELF
file and its symbol tables, are not visited.

A caller of a builder need not follow this order. The header
comes first, but after that, it can visit things in any
order in which a section or symbol comes before what refers
to it, and can add the relocations of several sections at
the same time.

@//=============================================================================
@section(~tag: "elf-names"){Names}

A section or symbol is visited with its name, which is
@rhombus(#"") if it has none. The contents of a string table
are not visited, since they are whichever names belong in it
(see @rhombus(ObjectVisitor.string_table)).

ELF gives names no particular encoding, so they are byte
strings. A visitor receives them from @rhombus(decode) as
@rhombus(ImmutableBytes, ~annot), exactly as they are in the
file. Where an annotation says
@rhombus(Bytes || ReadableString, ~annot), a builder also
accepts a mutable byte string, which it copies, or a string,
which it encodes as UTF-8. A name must not contain a NUL
character.

@//=============================================================================
@section(~tag: "elf-enumerations"){Enumerations}

Many ELF fields hold a value from an open-ended set of
constants. Each such field has an enumeration, such as
@rhombus(Machine, ~annot), that names common values as
symbols, but that is also satisfied by any other number that
fits in the field.

The decoder passes a symbol wherever one is defined, and a
number otherwise.
