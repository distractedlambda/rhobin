#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/macho/builder open
      rhobin/macho/decode open
      rhobin/macho/handle open
      rhobin/macho/header open
      rhobin/macho/visitor open
      rhombus open:
        except: Symbol)

@title(~tag: "macho-visitors"){Visitor Conventions}

A @deftech(~key: "Mach-O visitor"){visitor} is an instance
of @rhombus(ObjectVisitor, ~class), whose methods visit the
parts of an object. The relocations of each section are
visited by a @rhombus(RelocationVisitor, ~class), which
@rhombus(ObjectVisitor.relocations) returns.

This section describes what all of their methods have in
common.

@//=============================================================================
@section(~tag: "macho-visitor-results"){Results}

By default, every method does nothing and returns
@rhombus(#false), except that the @rhombus(finish, ~datum)
methods return @rhombus(#void).

What a method returns for a segment, section, or symbol
stands for the thing that it visited, and is passed back
wherever something refers to that. For example, the result
of @rhombus(ObjectVisitor.section) is what
@rhombus(ObjectVisitor.symbol) later receives as the
@rhombus(~section) of a symbol that the section defines.

The results of other methods are ignored, other than those
of @rhombus(ObjectVisitor.relocations) and
@rhombus(ObjectVisitor.finish).

Each visitor chooses its own representation. For a builder,
it is a @tech(~key: "Mach-O handle"){handle}. For a visitor
that has no use for references, it can be @rhombus(#false)
for everything.

@//=============================================================================
@section(~tag: "macho-visitor-checks"){Annotations and Requirements}

The annotation of a method's argument is what an
@rhombus(ObjectBuilder, ~class) requires, and what
@rhombus(decode) passes. The methods of
@rhombus(ObjectVisitor, ~class) and
@rhombus(RelocationVisitor, ~class) themselves accept
anything.

The exceptions are @rhombus(Segment, ~annot),
@rhombus(Section, ~annot), and @rhombus(Symbol, ~annot),
which are for arguments that other methods returned. A
builder requires them, but another visitor receives whatever
it chose to return.

Where the description of a method says that something
``must'' hold, a builder fails with an error if it does not.
Other visitors check nothing.

@//=============================================================================
@section(~tag: "macho-order"){Order}

A thing is visited before whatever refers to it, since the
arguments of a method are the results of other calls.

More specifically, @rhombus(decode) visits the parts of an
object in this order:
@itemlist(
  ~style: #'ordered,
  @item{the header, with
  @rhombus(ObjectVisitor.set_header);},

  @item{the @tech{load commands}, in the order of the file,
  each segment command followed by the sections in it;},

  @item{the entries of the symbol table, in order;},

  @item{the indirect symbols of each section that has any,
  with @rhombus(ObjectVisitor.set_indirect_symbols);},

  @item{the relocations of each section that has any, with
  @rhombus(ObjectVisitor.relocations) and the methods of the
  @rhombus(RelocationVisitor, ~class) that it returns; and},

  @item{the end of the object, with
  @rhombus(ObjectVisitor.finish).})

A caller of a builder need not follow this order. The header
must come first, but it can then visit things in any order
in which a thing comes before what refers to it. In
particular, a compiler can add symbols, and relocations of
several sections, as it goes.

@//=============================================================================
@section(~tag: "macho-names"){Names and Contents}

Mach-O gives names no particular encoding, so they are byte
strings:
@itemlist(
  @item{the names of segments, sections, and symbols; and},

  @item{linker options.})

A visitor receives them from @rhombus(decode) as
@rhombus(ImmutableBytes, ~annot), exactly as they are in the
file. Where an annotation says
@rhombus(Bytes || ReadableString, ~annot), a builder also
accepts a mutable byte string, which it copies, or a string,
which it encodes as UTF-8. None of them can contain a NUL
character.

The contents of sections and commands are byte strings, too.
They are @rhombus(ImmutableBytes, ~annot) from
@rhombus(decode), while a builder also accepts a mutable
byte string, which it copies.

@//=============================================================================
@section(~tag: "macho-open-enums"){Open-Ended Enumerations}

Many Mach-O fields hold values from an open-ended set of
constants. The enumeration for such a field (e.g.,
@rhombus(CpuType, ~annot)) names common values as symbols,
but is also satisfied by any number that fits the field.

Decoding produces a symbol for a value that has one, and a
number otherwise. A builder treats a number that has a
symbol just like that symbol.
