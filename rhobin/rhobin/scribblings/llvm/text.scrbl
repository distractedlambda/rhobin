#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/debug_info open
      rhobin/llvm/module_visitor open
      rhobin/llvm/text open
      rhobin/llvm/type open
      rhombus open)

@(def llvm_eval = make_rhombus_eval())

@examples(
  ~eval: llvm_eval
  ~hidden:
    import rhobin/llvm open
)

@title(~tag: "llvm-text"){Textual IR}

@docmodule(~open, rhobin/llvm/text)

@doc(
  class TextPrinter():
    extends ModuleVisitor
    constructor (
      out :: Port.Output,
      ~demangle: demangle :: maybe(Function.of_arity(1)) = #false)
){
  A @tech{visitor} whose @rhombus(ModuleVisitor.finish)
  method writes the module to @rhombus(out) as textual IR
  (the contents of an @filepath{.ll} file) and flushes it.

  The @rhombus(demangle) function, if any, is a
  @tech{demangler} (see @secref("disasm-demangling")), which
  makes the text easier to read:
  @itemlist(
    @item{It is called once for the name of each global
    value and comdat, as a byte string.},

    @item{If it returns a string, that is written in place
    of the name (after the @litchar{@"@"} or @litchar{$})
    exactly as it is, without quotes or escapes. Otherwise,
    the name is written as usual.})

  Text with demangled names is for people, not for LLVM,
  since a name such as @tt{shapes::area(int)} is not an
  identifier. For example, the following declares the C++
  function @tt{int area(int)}:

  @examples(
    ~eval: llvm_eval
    ~defn:
      fun declare_area(mv):
        mv.function("_Z4areai", Type.Function(i32, [i32]))
        mv.finish()
    ~repl:
      declare_area(TextPrinter(Port.Output.current()))
      declare_area(
        TextPrinter(
          Port.Output.current(),
          ~demangle: fun(name): name == #"_Z4areai" && "area(int)"))
  )
}

@doc(
  fun to_text(type :: Type) :: String
){
  Returns a type as textual IR, where an identified struct
  is written as its name.

  @examples(
    ~eval: llvm_eval
    ~repl:
      to_text(Type.Vector(4, i32, ~scalable: #true))
      to_text(Type.Struct([i8, Type.Ptr()]))
      to_text(Type.Struct([i8, Type.Ptr()], ~name: "pair"))
  )
}

@//=============================================================================
@section(~tag: "llvm-text-format"){Format}

The text is in the syntax that LLVM 23's parser (as in
@tt{llvm-as} or @tt{opt}) reads. It is @italic{not} meant to
match what @tt{llvm-dis} prints, from which it differs in
several ways:
@itemlist(
  @item{@bold{Metadata nodes} are numbered in the order in
  which they are visited, and each is written on a line of
  its own, including expressions. A debug location, however,
  is written inline (as @tt{!dbg !DILocation(...)}).},

  @item{@bold{Attribute groups} (such as @tt{#0}) are
  numbered in the order in which they are first used.},

  @item{@bold{Floating-point constants} are written in
  decimal if they are finite and of type @tt{half},
  @tt{bfloat}, @tt{float}, or @tt{double}, and in
  hexadecimal (such as @tt{f0x7FC00000}) otherwise.},

  @item{@bold{Names} are quoted (with escapes) iff they are
  not identifiers.},

  @item{@bold{Address spaces} are written wherever they
  differ from the default. That is the program address space
  of the module's data layout (@tt{P}) for functions and
  calls, and 0 for everything else, whatever the data layout
  says.},

  @item{@bold{The source file name} is written even if it is
  empty.},

  @item{@bold{Comments} are never written.})

@//=============================================================================
@section(~tag: "llvm-text-fidelity"){Reassembling the Text}

The text of a module assembles to the same module as its
bitcode, up to the following.

Textual IR cannot distinguish:
@itemlist(
  @item{the widths of the integers in debug information
  (such as the value of an enumerator), which LLVM's parser
  chooses for itself; and},

  @item{adjacent pieces of module assembly with the same
  target CPU and features, which the parser merges.})

The parser misreads even the text that @tt{llvm-dis} prints
in two cases:
@itemlist(
  @item{It drops the pointer-authentication data (see
  @rhombus(DIPtrAuthData, ~class)) of a derived type if its
  key is 0.},

  @item{It takes a positive numerator or denominator of a
  fixed-point type with a signed encoding to be negative.})

The parser also changes a module in the same ways that
LLVM's bitcode reader does, such as by upgrading the data
layout or the attributes of intrinsics.

@//=============================================================================
@section(~tag: "llvm-text-errors"){Checks and Errors}

Unlike the builders, a text printer checks a module only as
far as it needs to in order to write it. LLVM's parser or
verifier may reject the text of a module that is not valid
IR. In particular, the parser rejects two things that
bitcode can represent:
@itemlist(
  @item{a debug record whose location is not a
  @tt{DILocation}; and},

  @item{a use of the address of an unnamed block in a later
  function than the block's own.})

Printing fails with an error where textual IR cannot
represent the module:
@itemlist(
  @item{@bold{Names.} The name of a global value, identified
  struct, parameter, block, or instruction contains a NUL
  byte (which LLVM's parser would take to be the end of the
  name), or the name of named metadata is empty.},

  @item{@bold{Attributes.} An attribute has an unknown kind
  or an invalid encoding, or lacks the type or value that
  textual IR requires (such as a @tt{byval} without a
  type).},

  @item{@bold{Instructions.} The callee of a @tt{callbr} is
  not in the program address space, since textual IR gives a
  @tt{callbr} no other, or the mask of a scalable
  @tt{shufflevector} is neither all zeros nor all poison.},

  @item{@bold{Debug information.} A @tech{specialized node}
  lacks a field that textual IR requires, such as the scope
  of a @tt{DILocation} or the file of a @tt{DICompileUnit},
  or has a number that is too large for it, such as a
  @tt{DW_ATE} encoding above 255.})
