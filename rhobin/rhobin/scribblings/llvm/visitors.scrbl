#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/data_layout open
      rhobin/llvm/debug_info open
      rhobin/llvm/decode open
      rhobin/llvm/function_visitor open
      rhobin/llvm/handle open
      rhobin/llvm/module_visitor open
      rhobin/llvm/text open
      rhobin/llvm/type open
      rhombus open:
        except: Block)

@title(~tag: "llvm-visitors"){Visitor Conventions}

A @deftech{visitor} is an instance of
@rhombus(ModuleVisitor, ~class), whose methods visit the
parts of a module. The body of each function is visited by a
@rhombus(FunctionVisitor, ~class), which
@rhombus(ModuleVisitor.define) returns, and whose
@rhombus(module, ~datum) property is the module's visitor.

This section describes what all of their methods have in
common.

@//=============================================================================
@section(~tag: "llvm-visitor-results"){Results}

By default, every method does nothing and returns
@rhombus(#false), except that the @rhombus(finish, ~datum)
methods return @rhombus(#void).

What a method returns stands for the thing that it visited,
and is passed back wherever that thing is an operand. For
example, the result of @rhombus(ModuleVisitor.int) is what
@rhombus(FunctionVisitor.binary) later receives for that
integer. This applies to:
@itemlist(
  @item{global values and constants,},

  @item{metadata nodes,},

  @item{blocks, and},

  @item{parameters (by @rhombus(FunctionVisitor.param)) and
  the results of instructions.})

The results of other methods are ignored, other than those
of @rhombus(ModuleVisitor.define) and
@rhombus(ModuleVisitor.finish).

Each visitor chooses its own representation. For the
builders, it is a @tech{handle}. For a visitor that has no
use for operands, it can be @rhombus(#false) for everything.

@//=============================================================================
@section(~tag: "llvm-visitor-checks"){Annotations and Requirements}

The annotation of a method's argument is what the builders
and the text printer require, and what @rhombus(decode)
passes. The methods of @rhombus(ModuleVisitor, ~class) and
@rhombus(FunctionVisitor, ~class) themselves accept
anything.

There are two exceptions:
@itemlist(
  @item{The annotations @rhombus(Value, ~annot),
  @rhombus(Metadata, ~annot), and @rhombus(Block, ~annot)
  are for arguments that other methods returned. The
  builders and text printer require them, but another
  visitor receives whatever it chose to return.},

  @item{The methods for debug information check their
  arguments in every visitor (see
  @rhombus(DebugInfoVisitor, ~class)).})

Where the description of a method says that something
``must'' hold, a builder fails with an error if it does not.
The text printer checks less (see
@secref("llvm-text-errors")), and other visitors check
nothing.

@//=============================================================================
@section(~tag: "llvm-order"){Order}

A thing is visited before whatever refers to it, since the
operands of a method are the results of other calls.

More specifically, @rhombus(decode) visits the parts of a
module in this order:
@itemlist(
  ~style: #'ordered,
  @item{the module's properties (such as its target triple),
  module assembly, and comdats;},

  @item{all global values, in the order of the file, without
  the constants that belong to them;},

  @item{those constants, with
  @rhombus(ModuleVisitor.set_initializer) and the like, each
  constant preceded by its operands;},

  @item{the module's metadata nodes, its named metadata, and
  the metadata attachments of global values; and},

  @item{the bodies of functions.})

In the body of a function, all blocks are created first, and
then filled in order. Constants and metadata nodes that only
this function uses are visited before their first use.

A constant is visited only if something uses it, and once
for the module or for each function that uses it. If a
constant takes the address of a function's block (see
@rhombus(ModuleVisitor.block_address)), the decoder can call
@rhombus(ModuleVisitor.define) for that function early.

A caller of a builder or text printer need not follow this
order. It can visit things in any order in which operands
come first, and can fill the bodies of several functions at
the same time, except that:
@itemlist(
  @item{a @rhombus(ModuleBuilder, ~class) needs a comdat
  before the global values in it; and},

  @item{a @rhombus(TextPrinter, ~class) needs the data
  layout before any function or call (see
  @rhombus(ModuleVisitor.set_datalayout)).})

@//=============================================================================
@section(~tag: "llvm-forward-references"){Forward References}

Some things cannot be visited before what refers to them,
such as a value that a phi receives from later in a loop, or
a metadata node in a cycle. A @deftech{forward reference}
takes the place of such a thing:
@itemlist(
  ~style: #'ordered,
  @item{@rhombus(FunctionVisitor.forward) or
  @rhombus(ModuleVisitor.forward_metadata) returns the
  forward reference, which then serves as an operand.},

  @item{The thing itself is visited.},

  @item{@rhombus(FunctionVisitor.resolve) or
  @rhombus(ModuleVisitor.resolve_metadata) receives both.})

@//=============================================================================
@section(~tag: "llvm-names"){Names and Strings}

A global value, identified struct, parameter, block, or
instruction's result can be unnamed, in which case textual
IR refers to it by a number (such as @tt{@"@"0} or @tt{%1}).
Its name is then @rhombus(#false). An empty name is the same
as none, since bitcode cannot tell them apart. In contrast,
the name of a comdat or of named metadata can be empty.

LLVM gives most strings no particular encoding, so they are
byte strings:
@itemlist(
  @item{the names above, and those of sections and
  partitions;},

  @item{the strings of metadata;},

  @item{the keys and values of string attributes;},

  @item{the tags of operand bundles;},

  @item{inline assembly; and},

  @item{a module's source file name.})

A visitor receives them from @rhombus(decode) as
@rhombus(ImmutableBytes, ~annot), exactly as they are in the
file. Where an annotation says
@rhombus(Bytes || ReadableString, ~annot), the builders, the
text printer, and the constructors of types and attributes
also accept a mutable byte string, which they copy, or a
string, which they encode as UTF-8.

The names of things that LLVM or a target defines, such as
metadata kinds, synchronization scopes, and target CPUs, are
strings.
