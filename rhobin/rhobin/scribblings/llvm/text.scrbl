#lang rhombus/scribble/manual

@(import:
    meta_label:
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
  (that is, as the contents of an @filepath{.ll} file) and
  flushes it.

  The @rhombus(demangle) function, if any, is a
  @tech{demangler} (see @secref("disasm-demangling")), which
  makes the text easier to read. It receives the name of
  each global value and comdat of the module, as a byte
  string, and whatever string it returns is written in place
  of the name (after the @litchar{@"@"} or @litchar{$})
  exactly as it is, without quotes or escapes; it is called
  once for each name. Text with demangled names is therefore
  for people, not for LLVM: a demangled C++ name (such as
  @tt{shapes::area(int)}) is not an identifier. When the
  demangler returns a non-string, the name is written as
  usual.

  @examples(
    ~eval: llvm_eval
    ~defn:
      // Declares the C++ function `int area(int)`.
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

The text is in the syntax that LLVM 23's parser (as in
@tt{llvm-as} or @tt{opt}) reads. It is meant to be read by
LLVM as well as by people, but it is @italic{not} meant to
match what @tt{llvm-dis} prints, from which it differs in
several ways:
@itemlist(
  @item{Metadata nodes are numbered in the order in which
  they are visited, and each node is written on a line of
  its own, including expressions. A debug location, however,
  is written inline (as @tt{!dbg !DILocation(...)}).},

  @item{Attribute groups (such as @tt{#0}) are numbered in
  the order in which they are first used.},

  @item{A floating-point constant is written in decimal if
  its type is @tt{half}, @tt{bfloat}, @tt{float}, or
  @tt{double} and it is finite, and in hexadecimal (such as
  @tt{f0x7FC00000}) otherwise; a name is quoted (with
  escapes) iff it is not an identifier; and the module's
  source file name is written even if it is empty.},

  @item{The program address space of the module's data
  layout (@tt{P}) is the default for functions and calls,
  and address space 0 is the default for everything else,
  whatever the data layout says; @tt{addrspace(}...@tt{)} is
  written wherever an address space differs from its
  default.},

  @item{There are no comments.})

The text of a module assembles to the same module as its
bitcode, up to what textual IR cannot distinguish: the
widths of the integers in debug information (such as the
value of an enumerator), which LLVM's parser chooses for
itself, and the boundaries between adjacent pieces of module
assembly with the same target CPU and features, which it
merges. In two more cases, the parser misreads even the text
that @tt{llvm-dis} prints: it drops the
pointer-authentication data (see
@rhombus(DIPtrAuthData, ~class)) of a derived type if its
key is 0, and it takes a positive numerator or denominator
of a fixed-point type with a signed encoding to be negative.
(LLVM's parser also changes a module in the same ways that
its bitcode reader does, such as by upgrading the data
layout or the attributes of intrinsics.)

Unlike the builders, a text printer checks a module only as
far as it needs to in order to write it, so the text of a
module that is not valid IR may be rejected by LLVM's parser
(or verifier). In particular, the parser rejects a debug
record whose location is not a @tt{DILocation}, and a use of
the address of an unnamed block in a later function than the
block's own, both of which bitcode can represent.

Printing fails with an error where textual IR cannot
represent the module:
@itemlist(
  @item{the name of a global value, identified struct,
  parameter, block, or instruction contains a NUL byte
  (which LLVM's parser would take to be the end of the
  name), or the name of named metadata is empty;},

  @item{an attribute has an unknown kind or an invalid
  encoding, or lacks the type or value that textual IR
  requires (such as a @tt{byval} without a type);},

  @item{the callee of a @tt{callbr} is not in the program
  address space, since textual IR gives a @tt{callbr} no
  other; or the mask of a scalable @tt{shufflevector} is
  neither all zeros nor all poison; or},

  @item{a @tech{specialized node} lacks a field that textual
  IR requires, such as the scope of a @tt{DILocation} or the
  file of a @tt{DICompileUnit}, or has a number that is too
  large for it, such as a @tt{DW_ATE} encoding above 255.})
