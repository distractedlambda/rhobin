#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhombus open
      rhobin/llvm)

@(def llvm_eval = make_rhombus_eval())

@examples(
  ~eval: llvm_eval
  ~hidden:
    import rhobin/llvm
)

@title(~tag: "llvm"){LLVM IR}

@docmodule(rhobin/llvm)

The @rhombusmodname(rhobin/llvm) library reads and writes
@hyperlink("https://llvm.org/docs/BitCodeFormat.html"){LLVM bitcode}
(that is, the @filepath{.bc} files produced by @tt{clang
-emit-llvm -c} and @tt{llvm-as}), and prints LLVM IR as text
(as in an @filepath{.ll} file). It does so without LLVM
itself.

The library has no data structure for a module. Instead, a
module is a sequence of calls to the methods of a
@tech{visitor}, one for each global value, constant,
metadata node, instruction, and so on that the module
consists of:
@itemlist(
  @item{the function @rhombus(llvm.decode) makes the calls
  for the module in a bitcode file, and a compiler makes
  those for the module that it generates; whereas},

  @item{an @rhombus(llvm.ModuleBuilder, ~class) writes the
  module that it is called for as bitcode, an
  @rhombus(llvm.TextPrinter, ~class) writes it as textual
  IR, and a program's own subclass of
  @rhombus(llvm.ModuleVisitor, ~class) extracts whatever the
  program needs.})

Any of the former can be combined with any of the latter. In
particular, a compiler calls the methods of an
@rhombus(llvm.ModuleBuilder, ~class) to generate bitcode,
and @rhombus(llvm.decode) with an
@rhombus(llvm.TextPrinter, ~class) prints a bitcode file:

@examples(
  ~eval: llvm_eval
  ~defn:
    // The bitcode of a function that adds 1 to its argument.
    def inc_bytes:
      def i32 = llvm.i32
      def out = Port.Output.open_bytes()
      def mb = llvm.ModuleBuilder(out, ~source_filename: "inc.c")
      def f = mb.function("inc", llvm.FunctionType(i32, [i32]))
      def fb = mb.define(f, ~param_names: ["x"])
      def [x] = fb.params
      fb.position_at_end(fb.block("entry"))
      fb.ret(fb.binary(#'add, x, mb.int(i32, 1), ~name: "y"))
      mb.finish()
      out.get_bytes()
  ~repl:
    inc_bytes.length()
    llvm.decode(inc_bytes, llvm.TextPrinter(Port.Output.current()))
)

Only types (@secref("llvm-types")), attributes
(@secref("llvm-attributes")), and enumerations are plain
data, which compare with @rhombus(==).

The library reads and writes the format of LLVM 23, and
supports only opaque pointers (i.e., the single @tt{ptr}
type of each address space), so it cannot decode bitcode
that uses typed pointers (as LLVM wrote by default before
version 15). It prints textual IR, but cannot parse it.

@local_table_of_contents()

@//=============================================================================
@section(~tag: "llvm-visitors"){Visitors}

A @deftech{visitor} is an instance of
@rhombus(llvm.ModuleVisitor, ~class), whose methods visit
the parts of a module, other than the bodies of functions;
each body is visited by the methods of an
@rhombus(llvm.FunctionVisitor, ~class), which the module's
visitor returns from its @rhombus(llvm.ModuleVisitor.define)
method. By default, every method does nothing and returns
@rhombus(#false), so a subclass needs to override only the
ones that matter to it.

What a method returns stands for the thing that it visited,
and is passed back wherever that thing is an operand; that
is, the result of @rhombus(llvm.ModuleVisitor.int) is what
@rhombus(llvm.FunctionVisitor.binary) later receives for
that integer. This applies to constants, metadata nodes,
global values, blocks, and the results of instructions (as
well as parameters, by
@rhombus(llvm.FunctionVisitor.param)); the results of other
methods are ignored. Each visitor chooses its own
representation: for the builders, it is a @tech{handle}, and
for a visitor that has no use for operands, it can be
@rhombus(#false) for everything.

For example, the following visitor collects the names of the
functions that each function calls. Its
@rhombus(function, ~datum) method makes the name of a
function its representation, and since every other value is
represented by @rhombus(#false), so is the callee of a call
unless it is a function.

@examples(
  ~eval: llvm_eval
  ~defn:
    class CallGraphBody(callees :: MutableMap, caller):
      extends llvm.FunctionVisitor
      override method call(type, callee, args, ~& options):
        when callee
        | callees[caller] := (callees[caller] :: List).add(callee)
        #false
    class CallGraph():
      extends llvm.ModuleVisitor
      field callees :: MutableMap: MutableMap{}
      override method function(name, type, ~& options):
        name
      override method define(function, ~param_names: names = #false):
        callees[function] := []
        CallGraphBody(callees, function)
      override method finish():
        callees.snapshot()
)

@//=============================================================================
@subsection(~tag: "llvm-order"){Order and Forward References}

Since the operands of a method are the results of other
calls, a thing is visited before whatever refers to it. More
specifically, @rhombus(llvm.decode) visits the parts of a
module in this order:
@itemlist(
  @item{the module's properties (such as its target triple),
  module assembly, and comdats;},

  @item{all global values, in the order of the file, without
  the constants that belong to them;},

  @item{those constants (such as initializers), each
  constant preceded by its operands, with
  @rhombus(llvm.ModuleVisitor.set_initializer) and the
  like;},

  @item{the module's metadata nodes, its named metadata, and
  the metadata attachments of global values; and},

  @item{the bodies of functions. In each, all the blocks are
  created first, and then filled in order; the constants and
  metadata nodes that only this function uses are visited
  before their first use.})

A constant is visited only if something uses it, and once
for the module or for each function that uses it. The
decoder can call @rhombus(llvm.ModuleVisitor.define) early,
for a function whose blocks have their addresses taken by a
constant (see @rhombus(llvm.ModuleVisitor.block_address)).

Some things cannot be visited before what refers to them: a
value that a phi receives from later in a loop, for
instance, or a metadata node in a cycle. In place of such a
thing, a visitor receives a @deftech{forward reference},
which it returned from
@rhombus(llvm.FunctionVisitor.forward) or
@rhombus(llvm.ModuleVisitor.forward_metadata), and which is
followed, once the thing itself has been visited, by a call
to @rhombus(llvm.FunctionVisitor.resolve) or
@rhombus(llvm.ModuleVisitor.resolve_metadata) with both.

Neither the builders nor the text printer require exactly
this order; a compiler can visit things in any order in
which operands come first, and can fill the bodies of
several functions at the same time. The exceptions are that
an @rhombus(llvm.TextPrinter, ~class) needs the data layout
before any function or call (see
@rhombus(llvm.ModuleVisitor.set_datalayout)), and an
@rhombus(llvm.ModuleBuilder, ~class) needs a comdat before
the global values in it.

@//=============================================================================
@subsection(~tag: "llvm-names"){Names}

A global value, identified struct, parameter, block, or
instruction's result has a name, or is unnamed, in which
case textual IR refers to it by a number (such as @tt{@"@"0}
or @tt{%1}); a visitor receives @rhombus(#false) as the name
of the latter. An empty name is the same as none, since
bitcode cannot tell them apart. In contrast, the name of a
comdat or of named metadata can be empty.

Names are byte strings rather than strings, since LLVM gives
them no particular encoding (in particular, it does not
require them to be UTF-8), and so are the names of sections
and partitions, the strings of metadata, the keys and values
of string attributes, the tags of operand bundles, inline
assembly, and a module's source file name. A visitor always
receives an @rhombus(ImmutableBytes, ~annot) from
@rhombus(llvm.decode), exactly as it is in the file. For
convenience, however, wherever an annotation below says
@rhombus(Bytes || ReadableString, ~annot), the builders and
text printer accept a mutable byte string (which they copy)
or a string (which they encode as UTF-8), too, and so do the
constructors of types and attributes. The names of things
that LLVM or a target defines (such as metadata kinds,
synchronization scopes, and target CPUs) are strings.

@//=============================================================================
@section(~tag: "llvm-decoding"){Decoding}

@doc(
  fun llvm.decode(
    source :: Bytes || Port.Input,
    visitor :: llvm.ModuleVisitor
  )
){
  Decodes a bitcode file, which is either @rhombus(source)
  itself or read from it (until an end-of-file), visits its
  module with the @rhombus(visitor), and returns the result
  of the visitor's @rhombus(llvm.ModuleVisitor.finish)
  method, which it calls last. Decoding with an
  @rhombus(llvm.ModuleBuilder, ~class) therefore copies a
  module, and decoding with an
  @rhombus(llvm.TextPrinter, ~class) prints it. The file may
  start with the wrapper header that Apple platforms use,
  and may end with padding, of zeros or (as in LLVM) of up
  to 8 bytes of anything.

  If the visitor's @rhombus(llvm.ModuleVisitor.define)
  returns @rhombus(#false) for a function, as it does by
  default, that function's body is skipped, which costs
  little. The function's metadata attachments are visited
  even so, and if it has any, so are the metadata nodes that
  only this function uses.

  Decoding fails with an error if the input is not
  well-formed bitcode of a single module, including when a
  record that it needs has the wrong number of fields, holds
  an unknown code, or refers to a type, value, block, or
  metadata node by an ID that is out of range. Decoding also
  fails with an error if the module uses a feature that this
  library does not support (see
  @secref("llvm-unsupported")); it never drops anything
  silently, other than what @secref("llvm-normalization")
  lists as not preserved and the invalid UTF-8 noted in
  @secref("llvm-unsupported"). Since a malformed part of the
  file may be found only when the decoder reaches it, the
  @rhombus(visitor) may have visited other parts by then;
  the builders and text printer, however, write nothing
  before their @rhombus(llvm.ModuleVisitor.finish) method is
  called.

  Continuing the example in @secref("llvm-visitors"):

  @examples(
    ~eval: llvm_eval
    ~defn:
      def calls_bytes:
        def void_fn = llvm.FunctionType(#'void)
        def out = Port.Output.open_bytes()
        def mb = llvm.ModuleBuilder(out)
        def [f, g, h]:
          for List (name in ["f", "g", "h"]):
            mb.function(name, void_fn)
        for ([caller, callees] in [[f, [g, h]], [g, [g]]]):
          def fb = mb.define(caller)
          fb.position_at_end(fb.block())
          for (callee in callees): fb.call(void_fn, callee, [])
          fb.ret_void()
        mb.finish()
        out.get_bytes()
    ~repl:
      llvm.decode(calls_bytes, CallGraph())
  )
}

@//=============================================================================
@section(~tag: "llvm-builders"){Builders}

A @deftech{module builder} and a @deftech{function builder}
are visitors that write bitcode. They have the methods of
@rhombus(llvm.ModuleVisitor, ~class) and
@rhombus(llvm.FunctionVisitor, ~class), respectively, which
return handles: a @deftech{handle} is a small object that
stands for the thing that the method added to the module, to
pass to other methods of the same module's builders.
Moreover, the builders have some methods and properties of
their own, which help with generating code as a compiler
does: an insertion point can move anywhere, a phi can be
completed after the fact, and names are made unique.

Nothing is written before the module is finished, since a
bitcode file starts with things (such as its table of types)
that depend on everything else.

The builders check their arguments as far as the bitcode
format and LLVM's reader require; that is, a method fails
with an error if an operand does not have the type that the
instruction implies, a name is already in use, a flag is not
allowed on the operation, a type is one that LLVM does not
allow there, and the like. A call that fails adds nothing. A
module that is written successfully may still be invalid IR
in other respects (such as a phi that is not at the start of
its block, or a use that is not dominated by its
definition), which LLVM's verifier (e.g., @tt{opt
-passes=verify}) reports.

@examples(
  ~eval: llvm_eval
  ~defn:
    // Defines `sum`, which adds up the numbers below a
    // positive `n`.
    fun define_sum(mb):
      def i32 = llvm.i32
      def f = mb.function("sum", llvm.FunctionType(i32, [i32]))
      def fb = mb.define(f, ~param_names: ["n"])
      def [n] = fb.params
      def entry = fb.block("entry")
      def loop = fb.block("loop")
      def exit = fb.block("exit")
      def zero = mb.int(i32, 0)
      fb.position_at_end(entry)
      fb.br(loop)
      fb.position_at_end(loop)
      def i = fb.phi(i32, [[zero, entry]], ~name: "i")
      def acc = fb.phi(i32, [[zero, entry]], ~name: "acc")
      def acc_next = fb.binary(#'add, acc, i, ~name: "acc")
      def i_next = fb.binary(#'add, i, mb.int(i32, 1), ~name: "i")
      fb.add_incoming(i, i_next, loop)
      fb.add_incoming(acc, acc_next, loop)
      fb.cond_br(fb.icmp(#'eq, i_next, n), exit, loop)
      fb.position_at_end(exit)
      fb.ret(acc_next)
      #void
  ~repl:
    def out = Port.Output.open_bytes()
    def mb = llvm.ModuleBuilder(out, ~triple: "aarch64-unknown-linux-gnu")
    define_sum(mb)
    mb.finish()
    llvm.decode(out.get_bytes(), llvm.TextPrinter(Port.Output.current()))
)

@doc(
  interface llvm.Value
  property (v :: llvm.Value).type :: llvm.Type
  property (v :: llvm.Value).name :: maybe(ImmutableBytes)
  interface llvm.Metadata
  interface llvm.Block
  property (b :: llvm.Block).name :: maybe(ImmutableBytes)
){
  The handles that stand for a value (a constant, a global
  value, a parameter, the result of an instruction, or
  metadata as an operand), for metadata (a node, or a
  @rhombus(DIArgList, ~datum) of a function), and for a
  block, respectively. The text printer's methods return
  objects that satisfy these annotations, too, though a
  handle can be used only with the module that it was made
  for.

  The @rhombus(llvm.Value.type) property is the value's
  type; that of a global value is @tt{ptr} in its address
  space. The @rhombus(llvm.Value.name) property is the name
  of a global value, parameter, or instruction's result, or
  @rhombus(#false) if it has none (as for constants), and
  @rhombus(llvm.Block.name) is that of a block. A name is
  the one that the value or block actually has, which can
  differ from the one that was asked for (see
  @rhombus(llvm.FunctionBuilder, ~class)).

  Equal constants of a module have the same handle, and so
  do equal nodes of metadata (unless they are distinct), as
  in LLVM.
}

@//=============================================================================
@subsection(~tag: "llvm-module-builders"){Module Builders}

@doc(
  class llvm.ModuleBuilder():
    extends llvm.ModuleVisitor
    constructor (
      out :: Port.Output,
      ~source_filename: source_filename :: Bytes || ReadableString = #"",
      ~triple: triple :: String = "",
      ~datalayout: datalayout :: String = "")
){
  A @tech{module builder}, whose
  @rhombus(llvm.ModuleVisitor.finish) method writes the
  module to @rhombus(out) as a bitcode file and flushes it.
  The other arguments are the same as calling
  @rhombus(llvm.ModuleVisitor.set_source_filename),
  @rhombus(llvm.ModuleVisitor.set_triple), and
  @rhombus(llvm.ModuleVisitor.set_datalayout).

  Finishing fails with an error if the module is incomplete;
  that is, if an alias has no aliasee, an ifunc has no
  resolver, a @tech{forward reference} is not resolved, or a
  function's body is incomplete, as described for
  @rhombus(llvm.FunctionBuilder, ~class). Finishing a module
  that has already been finished is an error.
}

@doc(
  method (mb :: llvm.ModuleBuilder).named_global(
    name :: Bytes || ReadableString
  ) :: maybe(llvm.Value)
  method (mb :: llvm.ModuleBuilder).fresh_name(
    base :: Bytes || ReadableString
  ) :: Bytes
){
  The @rhombus(llvm.ModuleBuilder.named_global) method
  returns the global value that has the given
  @rhombus(name), or @rhombus(#false) if the module has
  none, so that a compiler can declare a function only when
  it is first used, for instance.

  The @rhombus(llvm.ModuleBuilder.fresh_name) method returns
  a name that no global value of the module has, and
  reserves it for a value that is added later: the
  @rhombus(base) if that is free, and otherwise the
  @rhombus(base) followed by a period and a number (e.g.,
  @rhombus(#"str.1") for @rhombus("str")), as LLVM makes the
  names of global values unique. Unlike the names of a
  function's parameters, blocks, and instructions, those of
  global values are significant beyond the module (to a
  linker, for instance), so a module builder makes them
  unique only on request, and adding a value under a name
  that is taken is an error.
}

@doc(
  method (mb :: llvm.ModuleBuilder).global_string(
    bstr :: Bytes || ReadableString,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~nul_terminated: nul_terminated :: Boolean = #true,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0
  ) :: llvm.Value
){
  Adds a global variable that holds the bytes of
  @rhombus(bstr), followed by a 0 byte if
  @rhombus(nul_terminated), and returns it. Like the strings
  that LLVM's @tt{IRBuilder::CreateGlobalString} makes, the
  variable is private, constant, and @tt{unnamed_addr}, with
  an alignment of 1.

  Without a @rhombus(name), the variable is unnamed, and it
  is shared by every call with the same contents and address
  space. With a @rhombus(name), the variable is named by
  @rhombus(llvm.ModuleBuilder.fresh_name) after it (so that,
  e.g., all of a module's strings can be named after
  @rhombus(".str"), as by clang), and is not shared.
}

@//=============================================================================
@subsection(~tag: "llvm-function-builders"){Function Builders}

@doc(
  class llvm.FunctionBuilder():
    extends llvm.FunctionVisitor
    constructor ~none
  property (fb :: llvm.FunctionBuilder).function :: llvm.Value
  property (fb :: llvm.FunctionBuilder).params :: List.of(llvm.Value)
){
  A @tech{function builder}, which the
  @rhombus(llvm.ModuleVisitor.define) method of an
  @rhombus(llvm.ModuleBuilder, ~class) returns for the body
  of a function; and the function and its parameters. It
  starts with no blocks and no insertion point.

  Each of the function's parameters, blocks, and results of
  instructions gets a name that none of the others has, if
  it gets one at all: the name that is asked for if that is
  free, and otherwise that name with a number appended
  (e.g., @rhombus(#"x1") for @rhombus("x")), as LLVM makes
  such names unique.

  Its @rhombus(llvm.FunctionVisitor.finish) method checks
  that the body is complete, but need not be called, since
  the module builder's @rhombus(llvm.ModuleVisitor.finish)
  checks the same. It fails with an error if there are no
  blocks, if a block is empty or does not end with a
  @tech{terminator}, if a @tech{forward reference} is not
  resolved, or if @tech{debug records} do not precede an
  instruction.
}

@doc(
  method (fb :: llvm.FunctionBuilder).position_at_start(
    block :: llvm.Block
  ) :: Void
  property (fb :: llvm.FunctionBuilder).insertion_block
    :: maybe(llvm.Block)
  method (fb :: llvm.FunctionBuilder).is_terminated(
    block :: maybe(llvm.Block) = #false
  ) :: Boolean
  method (fb :: llvm.FunctionBuilder).move_block_to_end(
    block :: llvm.Block
  ) :: Void
){
  The @rhombus(llvm.FunctionBuilder.position_at_start)
  method sets the insertion point to the start of the
  @rhombus(block), as
  @rhombus(llvm.FunctionVisitor.position_at_end) does to its
  end. Since each instruction is inserted after the one
  inserted before it at the same position, instructions
  inserted at the start of a block stay in the order in
  which they are inserted, before the instructions that the
  block already had; this suits the allocas of an entry
  block, for instance, which a compiler may generate after
  the entry block is otherwise complete.

  The @rhombus(llvm.FunctionBuilder.insertion_block)
  property is the block of the insertion point, or
  @rhombus(#false) if there is none, and
  @rhombus(llvm.FunctionBuilder.is_terminated) reports
  whether the @rhombus(block) (or else the insertion block)
  ends with a @tech{terminator}, so that a compiler can
  avoid adding a branch after a return, for instance.

  Moving a block to the end changes only the order in which
  blocks are listed (where the first is the entry block),
  which is useful for putting a block that is added early
  (such as the block that a loop exits to, which the loop's
  branches refer to) after the blocks that are generated in
  the meantime.
}

@doc(
  method (fb :: llvm.FunctionBuilder).add_incoming(
    phi :: llvm.Value,
    value :: llvm.Value,
    block :: llvm.Block
  ) :: Void
){
  Adds an incoming @rhombus(value) from the @rhombus(block)
  to the end of the @rhombus(phi), which must be the result
  of @rhombus(llvm.FunctionVisitor.phi). This permits a phi
  to be inserted before the values that flow into it exist,
  as for a loop's induction variable, without a
  @tech{forward reference}.
}

@//=============================================================================
@section(~tag: "llvm-text"){Textual IR}

@doc(
  class llvm.TextPrinter():
    extends llvm.ModuleVisitor
    constructor (
      out :: Port.Output,
      ~demangle: demangle :: maybe(Function.of_arity(1)) = #false)
){
  A @tech{visitor} whose @rhombus(llvm.ModuleVisitor.finish)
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
    ~repl:
      llvm.decode(
        calls_bytes,
        llvm.TextPrinter(
          Port.Output.current(),
          ~demangle: fun(name): name == #"h" && "helper()"))
  )
}

@doc(
  fun llvm.to_text(type :: llvm.Type) :: String
){
  Returns a type as textual IR, where an identified struct
  is written as its name.

  @examples(
    ~eval: llvm_eval
    ~repl:
      llvm.to_text(llvm.VectorType(4, llvm.i32, ~scalable: #true))
      llvm.to_text(llvm.StructType([llvm.i8, llvm.ptr]))
      llvm.to_text(llvm.StructType([llvm.i8, llvm.ptr], ~name: "pair"))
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
@rhombus(llvm.DIPtrAuthData, ~class)) of a derived type if
its key is 0, and it takes a positive numerator or
denominator of a fixed-point type with a signed encoding to
be negative. (LLVM's parser also changes a module in the
same ways that its bitcode reader does, such as by upgrading
the data layout or the attributes of intrinsics.)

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

@//=============================================================================
@section(~tag: "llvm-module"){Module Visitors}

@doc(
  class llvm.ModuleVisitor():
    nonfinal
){
  A @tech{visitor} for a module, whose methods this section
  and the following ones describe, up to
  @secref("llvm-debug-info"). Each does nothing and returns
  @rhombus(#false) by default, except that the methods for
  @tech{specialized nodes} check their arguments, and that
  @rhombus(llvm.ModuleVisitor.finish) returns
  @rhombus(#void).

  The annotations that are shown for the arguments of a
  method are those that the builders and the text printer
  require, and those of the arguments that
  @rhombus(llvm.decode) passes; other than for specialized
  nodes, the methods of @rhombus(llvm.ModuleVisitor, ~class)
  and @rhombus(llvm.FunctionVisitor, ~class) themselves
  accept anything. The annotations
  @rhombus(llvm.Value, ~annot),
  @rhombus(llvm.Metadata, ~annot), and
  @rhombus(llvm.Block, ~annot) are meant for the builders
  and text printer: they are for the arguments that other
  methods returned, which another visitor receives in the
  form that it chose. In contrast to the builders' checks,
  the errors described for a method are only those of the
  builders, unless noted otherwise.
}

@doc(
  method (mv :: llvm.ModuleVisitor).finish()
){
  Visits the end of the module, after everything else. The
  builder and the text printer write the module when this is
  called, and return @rhombus(#void); @rhombus(llvm.decode)
  returns whatever this method does.

  If the builder or text printer fails with an error here,
  it may have written part of its output, and it cannot be
  used any further.
}

@doc(
  method (mv :: llvm.ModuleVisitor).set_source_filename(
    name :: Bytes || ReadableString
  )
  method (mv :: llvm.ModuleVisitor).set_triple(triple :: String)
  method (mv :: llvm.ModuleVisitor).set_datalayout(
    datalayout :: String
  )
){
  Visits the module's source file name, target triple, or
  data layout, respectively. A module has none until it is
  set, and @rhombus(llvm.decode) does not visit an empty
  one.

  Since the text of functions and calls depends on the
  program address space that the data layout gives, an
  @rhombus(llvm.TextPrinter, ~class) needs the data layout
  before any of them.
}

@doc(
  method (mv :: llvm.ModuleVisitor).module_asm(
    asm :: Bytes || ReadableString,
    ~target_cpu: target_cpu :: String = "",
    ~target_features: target_features :: String = ""
  )
){
  Visits a piece of the module's inline assembly (a group of
  @tt{module asm} lines in textual IR), and the target CPU
  and target features for which to assemble it, where
  @rhombus("") means those of the module. The latter
  correspond to the properties of textual IR, as in
  @tt{module asm(target_cpu: "cortex-a57", target_features:
  "+crc")}, which LLVM 23 writes as
  @tt{MODULE_CODE_ASM_PROPERTY} records; they let a module
  combine assembly written for different subtargets (e.g.,
  when LTO links modules compiled with different options).

  A module builder adds a newline to a piece that does not
  end with one, joins it to the previous piece if that has
  the same target CPU and features, and ignores an empty
  piece, as LLVM does.
}

@doc(
  method (mv :: llvm.ModuleVisitor).comdat(
    name :: Bytes || ReadableString,
    selection :: llvm.ComdatSelection = #'any
  )
  enum llvm.ComdatSelection
  | any
  | exactmatch
  | largest
  | nodeduplicate
  | samesize
){
  Visits a comdat, which global variables and functions can
  belong to (by its @rhombus(name)), and its selection kind,
  which determines how a linker chooses among comdats of the
  same name. Adding a comdat to a module builder again has
  no effect, but it is an error if the selection kind
  differs.
}

@//=============================================================================
@subsection(~tag: "llvm-globals"){Global Values}

@doc(
  method (mv :: llvm.ModuleVisitor).global_variable(
    name :: maybe(Bytes || ReadableString),
    type :: llvm.Type,
    ~constant: constant :: Boolean = #false,
    ~linkage: linkage :: llvm.Linkage = #'external,
    ~visibility: visibility :: llvm.Visibility = #'default,
    ~dll_storage: dll_storage :: llvm.DllStorage = #'default,
    ~thread_local: thread_local :: llvm.ThreadLocal = #'none,
    ~unnamed_addr: unnamed_addr :: llvm.UnnamedAddr = #'none,
    ~externally_initialized: externally_initialized :: Boolean = #false,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~alignment: alignment :: maybe(llvm.Alignment) = #false,
    ~section: section :: maybe(Bytes || ReadableString) = #false,
    ~comdat: comdat :: maybe(Bytes || ReadableString) = #false,
    ~dso_local: dso_local :: Boolean = #false,
    ~partition: partition :: Bytes || ReadableString = #"",
    ~sanitizer: sanitizer :: Set.of(llvm.SanitizerFlag) = Set{},
    ~code_model: code_model :: maybe(llvm.CodeModel) = #false,
    ~attributes: attributes :: Set.of(llvm.Attribute) = Set{}
  )
  method (mv :: llvm.ModuleVisitor).set_initializer(
    global :: llvm.Value,
    value :: llvm.Value
  )
){
  Visits a global variable, and the @tech{constant} that
  initializes it. A variable without an initializer is a
  declaration.

  The @rhombus(type) is the type of the variable's value,
  rather than of the variable itself, which is a pointer in
  the @rhombus(addrspace); the @rhombus(type) must be a
  valid element type of an array (i.e., anything other than
  @rhombus(#'void), @rhombus(#'label), @rhombus(#'metadata),
  @rhombus(#'token), @rhombus(#'x86_amx), or an
  @rhombus(llvm.FunctionType, ~class)), and the initializer
  must be of that type. A @rhombus(constant) variable is one
  whose value never changes. The @rhombus(section) refers to
  a section by name, and the @rhombus(comdat) to a comdat,
  which must have been visited before. The other arguments
  correspond directly to the keywords of textual IR (such as
  @tt{thread_local(initialexec)} or
  @tt{externally_initialized}), and moreover:
  @itemlist(
    @item{The @rhombus(partition) names the partition of the
    program (in the sense of a linker that splits a program
    into a main part and parts that are loaded separately,
    as LLD can) to which the variable belongs, where
    @rhombus(#"") means the main one; this is @tt{partition
    "@italic{name}"} in textual IR.},

    @item{The @rhombus(sanitizer) flags exempt the variable
    from instrumentation by AddressSanitizer
    (@rhombus(#'no_sanitize_address)) or HWAddressSanitizer
    (@rhombus(#'no_sanitize_hwaddress)), subject it to
    memory tagging (@rhombus(#'sanitize_memtag)), or mark it
    as dynamically initialized in the sense of C++, so that
    AddressSanitizer checks it for violations of the
    one-definition rule
    (@rhombus(#'sanitize_address_dyninit)).},

    @item{The @rhombus(code_model), unless it is
    @rhombus(#false), overrides the code model of the module
    for the variable (as @tt{code_model "large"} does).},

    @item{The @rhombus(attributes) are the variable's own
    attributes (as @tt{#0} refers to in textual IR), which
    are usually string attributes, such as those that
    @tt{#pragma clang section} produces (e.g.,
    @rhombus(llvm.StringAttr("bss-section", ".bss.mine"))).})

  A global value of any kind whose linkage is local (i.e.,
  @rhombus(#'internal) or @rhombus(#'private)) cannot have a
  visibility or DLL storage class other than
  @rhombus(#'default).
}

@doc(
  method (mv :: llvm.ModuleVisitor).function(
    name :: maybe(Bytes || ReadableString),
    type :: llvm.FunctionType,
    ~linkage: linkage :: llvm.Linkage = #'external,
    ~visibility: visibility :: llvm.Visibility = #'default,
    ~dll_storage: dll_storage :: llvm.DllStorage = #'default,
    ~cc: cc :: llvm.CallingConv = #'ccc,
    ~attributes: attributes :: llvm.AttributeList = llvm.AttributeList(),
    ~alignment: alignment :: maybe(llvm.Alignment) = #false,
    ~preferred_alignment: preferred_alignment :: maybe(llvm.Alignment) = #false,
    ~section: section :: maybe(Bytes || ReadableString) = #false,
    ~gc: gc :: maybe(String) = #false,
    ~unnamed_addr: unnamed_addr :: llvm.UnnamedAddr = #'none,
    ~comdat: comdat :: maybe(Bytes || ReadableString) = #false,
    ~dso_local: dso_local :: Boolean = #false,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~partition: partition :: Bytes || ReadableString = #""
  )
  method (mv :: llvm.ModuleVisitor).set_personality(
    function :: llvm.Value,
    value :: llvm.Value
  )
  method (mv :: llvm.ModuleVisitor).set_prefix(
    function :: llvm.Value,
    value :: llvm.Value
  )
  method (mv :: llvm.ModuleVisitor).set_prologue(
    function :: llvm.Value,
    value :: llvm.Value
  )
){
  Visits a function, which is a declaration unless its body
  is visited, too (see @rhombus(llvm.ModuleVisitor.define));
  and the @tech{constants} that belong to it.

  The @rhombus(cc) is the function's calling convention, and
  the @rhombus(attributes) are the attributes of the
  function, its result, and its parameters. The @rhombus(gc)
  names the function's garbage collector. The
  @rhombus(section), @rhombus(comdat), and
  @rhombus(partition) are as for
  @rhombus(llvm.ModuleVisitor.global_variable), and the
  other arguments correspond directly to the keywords of
  textual IR. In particular, the
  @rhombus(preferred_alignment) (@tt{prefalign}) is a hint
  for the function's alignment, in contrast to the
  @rhombus(alignment) (@tt{align}), which is a minimum; the
  function's final alignment is generally somewhere between
  the two.

  The personality is the function's exception-handling
  personality (usually another function). The prefix data
  and prologue data (@tt{prefix} and @tt{prologue} in
  textual IR) are constants that a code generator emits
  immediately before the function's entry point and at the
  start of its body, respectively.
}

@doc(
  method (mv :: llvm.ModuleVisitor).define(
    function :: llvm.Value,
    ~param_names: param_names :: maybe(List.of(maybe(Bytes || ReadableString))) = #false
  ) :: maybe(llvm.FunctionVisitor)
){
  Starts the body of a function, returning the
  @rhombus(llvm.FunctionVisitor, ~class) to visit it with,
  or @rhombus(#false) if the visitor is not interested in
  it. The result of an @rhombus(llvm.ModuleBuilder, ~class)
  is an @rhombus(llvm.FunctionBuilder, ~class).

  The @rhombus(param_names) name the function's parameters,
  where @rhombus(#false) (for the list, or for one of its
  elements) leaves a parameter unnamed. The list must have
  exactly one element for each parameter, and a function can
  be defined only once.
}

@doc(
  method (mv :: llvm.ModuleVisitor).alias(
    name :: maybe(Bytes || ReadableString),
    type :: llvm.Type,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~linkage: linkage :: llvm.Linkage = #'external,
    ~visibility: visibility :: llvm.Visibility = #'default,
    ~dll_storage: dll_storage :: llvm.DllStorage = #'default,
    ~thread_local: thread_local :: llvm.ThreadLocal = #'none,
    ~unnamed_addr: unnamed_addr :: llvm.UnnamedAddr = #'none,
    ~dso_local: dso_local :: Boolean = #false,
    ~partition: partition :: Bytes || ReadableString = #""
  )
  method (mv :: llvm.ModuleVisitor).set_aliasee(
    alias :: llvm.Value,
    value :: llvm.Value
  )
){
  Visits an alias, which is another name for the address
  that its aliasee computes, and that aliasee, a
  @tech{constant} (usually a global value, possibly offset
  by @rhombus(llvm.ModuleVisitor.const_gep)). The
  @rhombus(type) is the type of the value at that address,
  and the aliasee must be of type @tt{ptr} in the
  @rhombus(addrspace). The other arguments are as for
  @rhombus(llvm.ModuleVisitor.global_variable).
}

@doc(
  method (mv :: llvm.ModuleVisitor).ifunc(
    name :: maybe(Bytes || ReadableString),
    type :: llvm.Type,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~linkage: linkage :: llvm.Linkage = #'external,
    ~visibility: visibility :: llvm.Visibility = #'default,
    ~dso_local: dso_local :: Boolean = #false,
    ~partition: partition :: Bytes || ReadableString = #""
  )
  method (mv :: llvm.ModuleVisitor).set_resolver(
    ifunc :: llvm.Value,
    value :: llvm.Value
  )
){
  Visits an ifunc, which is a name for an address that a
  dynamic linker (or, on Mach-O, the first call) determines
  at run time by calling the ifunc's resolver, and that
  resolver, a @tech{constant} (usually a function that
  returns a pointer). The @rhombus(type) is the type of the
  value at that address (usually a function type), and the
  resolver must be of type @tt{ptr} in the
  @rhombus(addrspace). The other arguments are as for
  @rhombus(llvm.ModuleVisitor.global_variable).

  Bitcode records no DLL storage class, thread-local model,
  or @tt{unnamed_addr} for an ifunc, so it has none.
}

@doc(
  method (mv :: llvm.ModuleVisitor).attach_metadata(
    global :: llvm.Value,
    kind :: String,
    node :: llvm.Metadata
  )
){
  Visits a metadata attachment of a global variable,
  function, or ifunc, whose @rhombus(kind) is written
  without the @tt{!} of textual IR (e.g., @rhombus("dbg")).
  A global value can have several attachments of the same
  kind (such as the @tt{!type} attachments of a vtable, one
  for each type that it is compatible with), whose order is
  preserved; the order of attachments of different kinds is
  not. An alias has no attachments.
}

@doc(
  annot.macro 'llvm.Alignment'
){
  Satisfied by a power of two that is at most
  2@superscript{32}, the largest alignment that LLVM
  supports.
}

@doc(
  enum llvm.Linkage
  | external
  | appending
  | internal
  | extern_weak
  | common
  | private
  | available_externally
  | weak
  | weak_odr
  | linkonce
  | linkonce_odr
  enum llvm.Visibility
  | default
  | hidden
  | protected
  enum llvm.DllStorage
  | default
  | dllimport
  | dllexport
  enum llvm.ThreadLocal
  | none
  | general
  | localdynamic
  | initialexec
  | localexec
  enum llvm.UnnamedAddr
  | none
  | global
  | local
){
  A global value's linkage, visibility, DLL storage class,
  thread-local model (where @rhombus(#'general) corresponds
  to plain @tt{thread_local} in textual IR, and
  @rhombus(#'none) to a variable that is not thread-local),
  and significance of its address (@tt{unnamed_addr} or
  @tt{local_unnamed_addr}), respectively.
}

@doc(
  enum llvm.SanitizerFlag
  | no_sanitize_address
  | no_sanitize_hwaddress
  | sanitize_memtag
  | sanitize_address_dyninit
  enum llvm.CodeModel
  | tiny
  | small
  | kernel
  | medium
  | large
){
  The flags of a global variable's sanitizer metadata, and
  the code models that it can have, each named as in textual
  IR (see @rhombus(llvm.ModuleVisitor.global_variable)).
}

@doc(
  enum llvm.CallingConv
  | ~is_a Int.in(0, 1023)
  | ccc
  | fastcc
  | coldcc
  | ghccc
  | anyregcc
  | preserve_mostcc
  | preserve_allcc
  | swiftcc
  | cxx_fast_tlscc
  | tailcc
  | cfguard_checkcc
  | swifttailcc
  | preserve_nonecc
  | x86_stdcallcc
  | x86_fastcallcc
  | arm_apcscc
  | arm_aapcscc
  | arm_aapcs_vfpcc
  | msp430_intrcc
  | x86_thiscallcc
  | ptx_kernel
  | ptx_device
  | spir_func
  | spir_kernel
  | intel_ocl_bicc
  | x86_64_sysvcc
  | win64cc
  | x86_vectorcallcc
  | hhvmcc
  | hhvm_ccc
  | x86_intrcc
  | avr_intrcc
  | avr_signalcc
  | amdgpu_vs
  | amdgpu_gs
  | amdgpu_ps
  | amdgpu_cs
  | amdgpu_kernel
  | x86_regcallcc
  | amdgpu_hs
  | amdgpu_ls
  | amdgpu_es
  | aarch64_vector_pcs
  | aarch64_sve_vector_pcs
  | amdgpu_gfx
  | aarch64_sme_preservemost_from_x0
  | aarch64_sme_preservemost_from_x2
  | amdgpu_cs_chain
  | amdgpu_cs_chain_preserve
  | m68k_rtdcc
  | graalcc
  | riscv_vector_cc
  | aarch64_sme_preservemost_from_x1
  | amdgpu_gfx_whole_wave
  | cheriot_compartmentcallcc
  | cheriot_compartmentcalleecc
  | cheriot_librarycallcc
){
  A calling convention, where each enumerated symbol is the
  convention's name in textual IR; other conventions are
  represented by their numbers (as in @tt{cc 1023}).
}

@//=============================================================================
@section(~tag: "llvm-constants"){Constants}

A @deftech{constant} is a global value or the result of one
of the methods in this section. Where one of these methods
or @rhombus(llvm.ModuleVisitor.set_initializer) (and the
like) takes an @rhombus(llvm.Value, ~annot), it must be a
constant; and anywhere that an instruction takes an
@rhombus(llvm.Value, ~annot), it can be one.

@margin_note{LLVM's reader folds some constant expressions
as it reads them (such as an @tt{add} of two integer
constants, or a @tt{bitcast} to the same type), and this
library does not; @tt{llvm-dis} can therefore show a module
written by this library with simpler constants than it was
built with.}

@doc(
  method (mv :: llvm.ModuleVisitor).int(
    type :: llvm.IntType || llvm.VectorType,
    value :: Int
  )
  method (mv :: llvm.ModuleVisitor).byte(
    type :: llvm.ByteType || llvm.VectorType,
    value :: Int
  )
  method (mv :: llvm.ModuleVisitor).float(
    type :: llvm.FloatType || llvm.VectorType,
    bits :: Nat
  )
){
  Visits an integer, a byte (see
  @rhombus(llvm.ByteType, ~class)) whose bits are those of
  an integer, or a floating-point number, respectively; or,
  if the @rhombus(type) is a vector of such a type, a vector
  whose elements are all that number (a ``splat'').

  The builders and text printer accept any @rhombus(value),
  which they take modulo 2@superscript{@italic{w}} (where
  @italic{w} is the width of the type), so that @rhombus(-1)
  and @rhombus(255) are the same @tt{i8};
  @rhombus(llvm.decode) gives the unsigned one. A byte that
  holds a pointer (in whole or in part) or poison has no
  constant.

  A floating-point number is given by its @rhombus(bits),
  which must fit the width of its type. The bits are those
  of the IEEE format, except for @rhombus(#'x86_fp80), whose
  80 bits are those of the x87 format, and
  @rhombus(#'ppc_fp128), whose 128 bits are those of a pair
  of doubles (as LLVM's @tt{APFloat} holds them).
}

@doc(
  method (mv :: llvm.ModuleVisitor).null(type :: llvm.Type)
  method (mv :: llvm.ModuleVisitor).undef(type :: llvm.Type)
  method (mv :: llvm.ModuleVisitor).poison(type :: llvm.Type)
){
  Visits the zero value of a type (@tt{null},
  @tt{zeroinitializer}, @tt{none}, or simply @tt{0}),
  @tt{undef}, or @tt{poison}, respectively.

  A type has a zero value if it is an integer, byte,
  floating-point, pointer, array, vector, or
  @rhombus(#'token) type, a struct type that is not opaque,
  or a target extension type that has a @tt{zeroinitializer}
  (as described for @rhombus(llvm.TargetExtType, ~class)).
  The type of @tt{undef} or @tt{poison} cannot be
  @rhombus(#'void), @rhombus(#'label), @rhombus(#'metadata),
  or a function type.
}

@doc(
  method (mv :: llvm.ModuleVisitor).aggregate(
    type :: llvm.StructType || llvm.ArrayType || llvm.VectorType,
    elements :: List.of(llvm.Value)
  )
){
  Visits a struct, array, or vector of the
  @rhombus(elements), each of which must be of the
  corresponding element type of the @rhombus(type). The
  number of @rhombus(elements) must match the
  @rhombus(type), which cannot be a scalable vector type or
  an opaque struct.
}

@doc(
  method (mv :: llvm.ModuleVisitor).data(
    type :: llvm.ArrayType || llvm.VectorType,
    elements :: List.of(Nat)
  )
  method (mv :: llvm.ModuleVisitor).string(
    bstr :: Bytes || ReadableString
  )
){
  Visits an array or vector of numbers, more compactly than
  with @rhombus(llvm.ModuleVisitor.aggregate).

  The @rhombus(elements) of
  @rhombus(llvm.ModuleVisitor.data) are given as unsigned
  integers or bits (as for @rhombus(llvm.ModuleVisitor.int),
  @rhombus(llvm.ModuleVisitor.byte), and
  @rhombus(llvm.ModuleVisitor.float)), each of which must
  fit the element type; this corresponds to LLVM's
  @tt{ConstantDataSequential}. The element type must be an
  integer or byte type of 8, 16, 32, or 64 bits, or
  @rhombus(#'half), @rhombus(#'bfloat), @rhombus(#'float),
  or @rhombus(#'double). The number of @rhombus(elements)
  must match the @rhombus(type), which cannot be a scalable
  vector type.

  The @rhombus(llvm.ModuleVisitor.string) method visits an
  array of the type @tt{[@italic{n} x i8]} (where @italic{n}
  is the length of @rhombus(bstr)), which corresponds to
  @tt{c"..."} in textual IR. A C string's terminating NUL is
  part of the @rhombus(bstr). See also
  @rhombus(llvm.ModuleBuilder.global_string).
}

@doc(
  method (mv :: llvm.ModuleVisitor).const_cast(
    op :: llvm.CastOp,
    value :: llvm.Value,
    type :: llvm.Type
  )
  method (mv :: llvm.ModuleVisitor).const_binary(
    op :: llvm.BinaryOp,
    lhs :: llvm.Value,
    rhs :: llvm.Value,
    ~flags: flags :: Set.of(llvm.BinaryFlag) = Set{}
  )
){
  Visits a constant expression of a cast or binary
  operation, as for the instructions
  @rhombus(llvm.FunctionVisitor.cast) and
  @rhombus(llvm.FunctionVisitor.binary) (without fast-math
  flags).

  The @rhombus(op) must be one that LLVM 23 still has as a
  constant expression: for a cast, @rhombus(#'trunc),
  @rhombus(#'ptrtoint), @rhombus(#'ptrtoaddr),
  @rhombus(#'inttoptr), @rhombus(#'bitcast), or
  @rhombus(#'addrspacecast); and for a binary operation,
  @rhombus(#'add), @rhombus(#'sub), or @rhombus(#'xor),
  where only the first two can have @rhombus(flags)
  (@rhombus(#'nuw) or @rhombus(#'nsw)).
}

@doc(
  method (mv :: llvm.ModuleVisitor).const_gep(
    source_type :: llvm.Type,
    base :: llvm.Value,
    indices :: List.of(llvm.Value),
    ~flags: flags :: Set.of(llvm.GepFlag) = Set{},
    ~inrange: inrange :: maybe(llvm.InRange) = #false
  )
  class llvm.InRange(
    start :: Int,
    end :: Int,
    ~bits: bits :: Int.in(1, 8388608) = 64)
){
  Visits a constant expression of an address computation, as
  for the instruction @rhombus(llvm.FunctionVisitor.gep).
  LLVM 23 has no constant expressions of GEPs whose
  @rhombus(source_type) is scalable (i.e., a scalable vector
  type or scalable target extension type, or a struct or
  array type that contains one).

  The @rhombus(inrange), if any, corresponds to
  @tt{inrange(@italic{start}, @italic{end})} in textual IR:
  loads and stores through the result (or through pointers
  derived from it) are defined only at offsets from the
  result from the @rhombus(llvm.InRange.start) (inclusive)
  to the @rhombus(llvm.InRange.end) (exclusive). This
  permits an optimizer to split the global value into which
  the result points, and C++ compilers accordingly use it
  for every reference to a vtable in optimized code. The
  bounds are signed integers of @rhombus(llvm.InRange.bits)
  bits, which should be the index width of the
  @rhombus(base)'s address space (as the module's data
  layout gives it; that is, 64 unless the data layout says
  otherwise). The constructor of
  @rhombus(llvm.InRange, ~class) fails with an error unless
  the @rhombus(start) is less than the @rhombus(end) and
  both fit that width.

  @margin_note{LLVM itself represents an @tt{inrange} as a
  @tt{ConstantRange}, which can also be empty or wrap
  around; textual IR cannot express such ranges, however,
  and neither can this library.}
}

@doc(
  method (mv :: llvm.ModuleVisitor).const_extract_element(
    vec :: llvm.Value,
    index :: llvm.Value
  )
  method (mv :: llvm.ModuleVisitor).const_insert_element(
    vec :: llvm.Value,
    value :: llvm.Value,
    index :: llvm.Value
  )
  method (mv :: llvm.ModuleVisitor).const_shuffle_vector(
    v1 :: llvm.Value,
    v2 :: llvm.Value,
    mask :: List.of(maybe(Nat))
  )
){
  Visits a constant expression of a vector operation, as for
  the instructions
  @rhombus(llvm.FunctionVisitor.extract_element),
  @rhombus(llvm.FunctionVisitor.insert_element), and
  @rhombus(llvm.FunctionVisitor.shuffle_vector), except that
  each element of the @rhombus(mask) must be less than the
  total number of elements of @rhombus(v1) and @rhombus(v2).

  LLVM folds these expressions where it can, and so they
  mostly occur with scalable vectors, whose number of
  elements is unknown. In particular, LLVM represents
  @tt{splat (i32 1)} of the type @tt{<vscale x 4 x i32>} as
  the following:

  @rhombusblock(
    def t = llvm.VectorType(4, llvm.i32, ~scalable: #true)
    mv.const_shuffle_vector(
      mv.const_insert_element(
        mv.poison(t), mv.int(llvm.i32, 1), mv.int(llvm.i64, 0)),
      mv.poison(t),
      [0, 0, 0, 0])
  )
}

@doc(
  method (mv :: llvm.ModuleVisitor).inline_asm(
    type :: llvm.FunctionType,
    asm :: Bytes || ReadableString,
    constraints :: String = "",
    ~side_effects: side_effects :: Boolean = #false,
    ~align_stack: align_stack :: Boolean = #false,
    ~intel_dialect: intel_dialect :: Boolean = #false,
    ~can_throw: can_throw :: Boolean = #false
  )
){
  Visits inline assembly, which can only be the callee of a
  call, and which has the type @tt{ptr}. The @rhombus(type)
  is the function type of the call, and the @rhombus(asm)
  and @rhombus(constraints) are the assembly code and the
  constraint string; the flags correspond to the keywords
  @tt{sideeffect}, @tt{alignstack}, @tt{inteldialect}, and
  @tt{unwind} of textual IR, respectively.
}

@doc(
  method (mv :: llvm.ModuleVisitor).block_address(
    function :: llvm.Value,
    block :: llvm.Block
  )
){
  Visits the address of a @rhombus(block) of the
  @rhombus(function) (@tt{blockaddress(@"@"f, %bb)} in
  textual IR), which has the type of the @rhombus(function).
  This corresponds to GNU C's @tt{&&label}; its behavior is
  defined only as the address of an
  @rhombus(llvm.FunctionVisitor.indirect_br) or in a
  comparison with @tt{null}.

  The @rhombus(block) must be one of the
  @rhombus(function)'s, but not its entry block (which no
  branch can target). The address can appear anywhere that
  another constant can, such as in the initializer of a
  global variable or in a different function from the one
  that it refers to.
}

@doc(
  method (mv :: llvm.ModuleVisitor).dso_local_equivalent(
    global :: llvm.Value
  )
  method (mv :: llvm.ModuleVisitor).no_cfi(global :: llvm.Value)
){
  Visits a function that is equivalent to the
  @rhombus(global) but always defined in the current linkage
  unit (@tt{dso_local_equivalent @"@"f} in textual IR), as
  for the relative vtables of C++; or a reference to the
  @rhombus(global) itself, rather than to the jump table
  that control-flow integrity puts in its place (@tt{no_cfi
  @"@"f}), respectively. Each has the type of the
  @rhombus(global).

  The @rhombus(global) should be a function (or, for
  @tt{dso_local_equivalent}, an alias of one); LLVM's parser
  of textual IR checks this for @tt{dso_local_equivalent},
  but neither its bitcode reader nor its verifier does, and
  neither does a module builder.
}

@doc(
  method (mv :: llvm.ModuleVisitor).ptr_auth(
    pointer :: llvm.Value,
    key :: Int.in(0, 0xFFFFFFFF),
    ~discriminator: discriminator :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~addr_discriminator: addr_discriminator :: maybe(llvm.Value) = #false,
    ~deactivation_symbol: deactivation_symbol :: maybe(llvm.Value) = #false
  )
){
  Visits the @rhombus(pointer) signed with the @rhombus(key)
  (an @tt{i32} in textual IR), the integer
  @rhombus(discriminator) (an @tt{i64}), and the
  @rhombus(addr_discriminator), as for pointer
  authentication on AArch64; this corresponds to @tt{ptrauth
  (ptr @italic{pointer}, i32 @italic{key}, i64
  @italic{discriminator}, ptr @italic{addr_discriminator},
  ptr @italic{deactivation_symbol})}, and has the type of
  the @rhombus(pointer). The @rhombus(deactivation_symbol),
  unless it is null, is a symbol that disables the signing
  if it is defined (as the AArch64 psABI describes).

  The @rhombus(pointer), @rhombus(addr_discriminator), and
  @rhombus(deactivation_symbol) must be pointers, where
  @rhombus(#false) means a null @tt{ptr}.
}

@//=============================================================================
@section(~tag: "llvm-metadata"){Metadata}

A metadata node refers to other metadata, each piece of
which is a node (the result of one of the methods in this
section or in @secref("llvm-debug-info")), a @tech{constant}
(as metadata), a string (a byte string, or a string that is
encoded as UTF-8), or @rhombus(#false) for @tt{null}.

@doc(
  method (mv :: llvm.ModuleVisitor).md_tuple(
    elements :: List,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a metadata tuple (@tt{!{ ... }}, or @tt{distinct !{
  ... }} when @rhombus(distinct)), whose @rhombus(elements)
  are metadata, as described above.

  LLVM merges uniqued (i.e., non-distinct) nodes with the
  same elements, and so does a module builder.
}

@doc(
  method (mv :: llvm.ModuleVisitor).named_metadata(
    name :: Bytes || ReadableString,
    nodes :: List.of(llvm.Metadata)
  )
){
  Visits named metadata (@tt{!@italic{name} = !{ ... }}),
  which is a list of @rhombus(nodes). A module builder adds
  the @rhombus(nodes) to those that the @rhombus(name)
  already has, so that each part of a compiler can extend,
  e.g., @tt{llvm.module.flags}.
}

@doc(
  method (mv :: llvm.ModuleVisitor).forward_metadata()
  method (mv :: llvm.ModuleVisitor).resolve_metadata(
    forward :: llvm.Metadata,
    node :: llvm.Metadata
  )
){
  Returns a @tech{forward reference} to a node, or resolves
  one, respectively; the @rhombus(forward) then stands for
  the @rhombus(node). This permits cycles, such as the
  distinct node of a loop's @tt{llvm.loop} metadata, which
  refers to itself:

  @rhombusblock(
    def self = mb.forward_metadata()
    def loop = mb.md_tuple([self, mustprogress], ~distinct: #true)
    mb.resolve_metadata(self, loop)
  )
}

@//=============================================================================
@section(~tag: "llvm-debug-info"){Debug Information}

Debug information (as produced by @tt{clang -g}) is metadata
in the form of @deftech{specialized nodes}, such as
@tt{!DISubprogram(...)} and @tt{!DILocation(...)} in textual
IR, each of which is visited by the method of the same name
in snake case (e.g.,
@rhombus(llvm.ModuleVisitor.di_subprogram)). The result
stands for the node, like that of
@rhombus(llvm.ModuleVisitor.md_tuple); in particular, the
@tt{!dbg} attachments of global variables and functions are
ordinary attachments, of the kind @rhombus("dbg").
@secref("llvm-debug") describes the debug locations and
debug records of instructions.

The arguments of each method correspond to the fields of the
node in textual IR, in snake case (e.g.,
@rhombus(inlined_at) for @tt{inlinedAt}); the fields that
textual IR requires are positional arguments, and the others
are keyword arguments, whose defaults are LLVM's. More
specifically:
@itemlist(
  @item{An argument without an annotation is metadata, as
  for @rhombus(llvm.ModuleVisitor.md_tuple), with
  @rhombus(#false) for @tt{null}. Textual IR spells most of
  them as @tt{!@italic{n}}, but some (such as
  @tt{extraData}) can also be constants, and some (such as
  the scopes and base types of types) can also be strings,
  which identify types by their @tt{identifier}s.},

  @item{Sizes and offsets, as well as the bounds of
  subranges other than generic ones, are metadata, so that
  they can also be variables or expressions; but an integer
  is also allowed, and stands for a @tech{constant} of type
  @tt{i64}, as in @rhombus(~size: 32) for @tt{size: 32}.
  @rhombus(llvm.decode) gives such a constant as the result
  of @rhombus(llvm.ModuleVisitor.int).},

  @item{A field that LLVM keeps as a string is a byte string
  (or a string), where @rhombus(#"") means @tt{null}; LLVM
  keeps such strings canonical, i.e., null rather than
  empty. The @rhombus(~source) of a file is an exception,
  since it distinguishes an empty file from none.},

  @item{Other numbers are natural numbers of at most 32
  bits, unless their annotations say otherwise; DWARF
  constants (such as tags) are symbols where LLVM names
  them, and flags are sets of symbols (see
  @secref("llvm-debug-info-enums")).})

Each node is uniqued, unless its @rhombus(~distinct)
argument is @rhombus(#true) (for @tt{distinct
!DI@italic{...}(...)}), except that compile units and
assignment IDs are always distinct, and the definition of a
subprogram must be.

Unlike the other methods of
@rhombus(llvm.ModuleVisitor, ~class), these check their
arguments as described below, and fail with an error,
whether or not a visitor overrides
them.@margin_note{Overriding one of them replaces its checks
as well.} Nothing checks that a node refers to nodes of the
right kinds, which LLVM's verifier (e.g., @tt{opt
-passes=verify}) reports.

@//=============================================================================
@subsection(~tag: "llvm-debug-info-scopes"){Compile Units, Files, and Scopes}

@doc(
  method (mv :: llvm.ModuleVisitor).di_compile_unit(
    file,
    ~language: language :: maybe(llvm.DwarfLang) = #false,
    ~source_language_name: source_language_name :: maybe(llvm.DwarfLName) = #false,
    ~source_language_version: source_language_version :: Int.in(0, 0xFFFFFFFF) = 0,
    ~producer: producer :: Bytes || ReadableString = #"",
    ~is_optimized: is_optimized :: Boolean = #false,
    ~flags: flags :: Bytes || ReadableString = #"",
    ~runtime_version: runtime_version :: Int.in(0, 0xFFFFFFFF) = 0,
    ~split_debug_filename: split_debug_filename :: Bytes || ReadableString = #"",
    ~emission_kind: emission_kind :: llvm.DIEmissionKind = #'no_debug,
    ~enums: enums = #false,
    ~retained_types: retained_types = #false,
    ~globals: globals = #false,
    ~imports: imports = #false,
    ~macros: macros = #false,
    ~dwo_id: dwo_id :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~split_debug_inlining: split_debug_inlining :: Boolean = #true,
    ~debug_info_for_profiling: debug_info_for_profiling :: Boolean = #false,
    ~name_table_kind: name_table_kind :: llvm.DINameTableKind = #'default,
    ~ranges_base_address: ranges_base_address :: Boolean = #false,
    ~sysroot: sysroot :: Bytes || ReadableString = #"",
    ~sdk: sdk :: Bytes || ReadableString = #"",
    ~dialect: dialect :: maybe(llvm.DwarfDialect) = #false
  )
){
  Visits a compile unit (@tt{!DICompileUnit(...)}), which is
  always distinct. The @rhombus(enums),
  @rhombus(retained_types), @rhombus(globals),
  @rhombus(imports), and @rhombus(macros) are tuples of the
  corresponding nodes, and the @rhombus(flags) is the string
  of command-line flags (not DIFlags).

  The source language is either an unversioned DWARF
  language (the @rhombus(language), such as @rhombus(#'C11))
  or a versioned name (the @rhombus(source_language_name),
  such as @rhombus(#'C), with its
  @rhombus(source_language_version), as in DWARF 6), exactly
  one of which is required. Moreover, the
  @rhombus(language), if any, must be at most
  @rhombus(0xFFFF), and the
  @rhombus(source_language_version) must be 0 without a
  @rhombus(source_language_name).
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_file(
    filename :: Bytes || ReadableString,
    directory :: Bytes || ReadableString,
    ~checksum_kind: checksum_kind :: maybe(llvm.DIChecksumKind) = #false,
    ~checksum: checksum :: Bytes || ReadableString = #"",
    ~source: source :: maybe(Bytes || ReadableString) = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a source file (@tt{!DIFile(...)}). A checksum has
  both a kind and a value, or neither; a
  @rhombus(checksum_kind) without a @rhombus(checksum) (or
  vice versa) is an error. Unlike other strings, the
  @rhombus(source) (the file's contents, as embedded with
  @tt{clang -gembed-source}) distinguishes @rhombus(#"") (an
  empty file) from @rhombus(#false) (none).
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_subprogram(
    type,
    ~scope: scope = #false,
    ~name: name :: Bytes || ReadableString = #"",
    ~linkage_name: linkage_name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope_line: scope_line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~containing_type: containing_type = #false,
    ~virtual_index: virtual_index :: Int.in(0, 0xFFFFFFFF) = 0,
    ~this_adjustment: this_adjustment :: Int.in(-0x80000000, 0x7FFFFFFF) = 0,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~sp_flags: sp_flags :: Set.of(llvm.DISPFlag) = Set{},
    ~unit: unit = #false,
    ~template_params: template_params = #false,
    ~declaration: declaration = #false,
    ~retained_nodes: retained_nodes = #false,
    ~thrown_types: thrown_types = #false,
    ~annotations: annotations = #false,
    ~target_func_name: target_func_name :: Bytes || ReadableString = #"",
    ~key_instructions: key_instructions :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a subprogram (@tt{!DISubprogram(...)}), i.e., a
  function, which is attached to the function that it
  describes (as @rhombus("dbg")) when it is a definition.
  The @rhombus(type) is its
  @rhombus(llvm.ModuleVisitor.di_subroutine_type); the
  @rhombus(sp_flags) are its subprogram-specific flags
  (@tt{spFlags}), which subsume the @tt{isLocal},
  @tt{isDefinition}, @tt{isOptimized}, and @tt{virtuality}
  fields that textual IR also accepts; and the
  @rhombus(retained_nodes) are the local variables, labels,
  and the like that it keeps.

  A definition, whose @rhombus(sp_flags) include
  @rhombus(#'definition), must be distinct (as LLVM
  requires).
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_lexical_block(
    scope,
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~column: column :: Int.in(0, 0xFFFF) = 0,
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_lexical_block_file(
    scope,
    discriminator :: Int.in(0, 0xFFFFFFFF),
    ~file: file = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a lexical block (@tt{!DILexicalBlock(...)}), or a
  part of one in another file or with a discriminator
  (@tt{!DILexicalBlockFile(...)}).
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_namespace(
    scope,
    ~name: name :: Bytes || ReadableString = #"",
    ~export_symbols: export_symbols :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_module(
    scope,
    name :: Bytes || ReadableString,
    ~config_macros: config_macros :: Bytes || ReadableString = #"",
    ~include_path: include_path :: Bytes || ReadableString = #"",
    ~apinotes: apinotes :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~is_decl: is_decl :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_common_block(
    scope,
    ~declaration: declaration = #false,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a namespace (@tt{!DINamespace(...)}), where
  @rhombus(export_symbols) is for an inline namespace; a
  module (@tt{!DIModule(...)}), as of Clang or Fortran; or a
  Fortran common block (@tt{!DICommonBlock(...)}).
}

@//=============================================================================
@subsection(~tag: "llvm-debug-info-types"){Types}

@doc(
  method (mv :: llvm.ModuleVisitor).di_basic_type(
    ~tag: tag :: llvm.DwarfTag = #'base_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~data_size: data_size :: Int.in(0, 0xFFFFFFFF) = 0,
    ~encoding: encoding :: llvm.DwarfEncoding = 0,
    ~num_extra_inhabitants: num_extra_inhabitants :: Int.in(0, 0xFFFFFFFF) = 0,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_fixed_point_type(
    ~tag: tag :: llvm.DwarfTag = #'base_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~encoding: encoding :: llvm.DwarfEncoding = 0,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~kind: kind :: llvm.DIFixedPointKind = #'binary,
    ~factor: factor :: Int.in(-0x80000000, 0x7FFFFFFF) = 0,
    ~numerator: numerator :: Int = 0,
    ~numerator_bits: numerator_bits :: maybe(Int.in(1, 8388608)) = #false,
    ~denominator: denominator :: Int = 0,
    ~denominator_bits: denominator_bits :: maybe(Int.in(1, 8388608)) = #false,
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_string_type(
    ~tag: tag :: llvm.DwarfTag = #'string_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~string_length: string_length = #false,
    ~string_length_expression: string_length_expression = #false,
    ~string_location_expression: string_location_expression = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~encoding: encoding :: llvm.DwarfEncoding = 0,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a basic type (@tt{!DIBasicType(...)}), such as
  @tt{int}; a fixed-point type
  (@tt{!DIFixedPointType(...)}), as of Ada; or a string type
  (@tt{!DIStringType(...)}), as of Fortran.

  The @rhombus(numerator) and @rhombus(denominator) of a
  rational fixed-point type are integers of a width, as LLVM
  keeps them (its @tt{APInt}s). The width is part of the
  node; by default, it is the least width that holds the
  integer as a signed number, which is also what
  @tt{llvm-as} gives it. An integer that does not fit the
  width (either as a signed or as an unsigned number) is an
  error.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_derived_type(
    tag :: llvm.DwarfTag,
    base_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~offset: offset = #false,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~extra_data: extra_data = #false,
    ~dwarf_address_space: dwarf_address_space :: maybe(Int.in(0, 0xFFFFFFFF)) = #false,
    ~annotations: annotations = #false,
    ~ptr_auth: ptr_auth :: maybe(llvm.DIPtrAuthData) = #false,
    ~distinct: distinct :: Boolean = #false
  )
  class llvm.DIPtrAuthData(
    key :: Int.in(0, 15),
    ~is_address_discriminated: is_address_discriminated :: Boolean = #false,
    ~extra_discriminator: extra_discriminator :: Int.in(0, 0xFFFF) = 0,
    ~isa_pointer: isa_pointer :: Boolean = #false,
    ~authenticates_null_values: authenticates_null_values :: Boolean = #false)
){
  Visits a type derived from another
  (@tt{!DIDerivedType(...)}), which is its
  @rhombus(base_type); depending on its tag, it is a
  pointer, reference, @tt{typedef}, qualified type, member,
  inheritance, or the like. The
  @rhombus(dwarf_address_space), if any, is that of the
  memory that a pointer refers to.

  The @rhombus(ptr_auth) is the pointer-authentication data
  of an @rhombus(#'LLVM_ptrauth_type) (whose fields are the
  @tt{ptrAuth@italic{...}} fields of textual IR), which LLVM
  keeps @italic{in place of} the alignment; accordingly,
  pointer-authentication data with another tag is an error,
  and so is an alignment other than 0 with that tag. Bitcode
  represents the absence of the data as 0, so the
  constructor of @rhombus(llvm.DIPtrAuthData, ~class) fails
  with an error if all the fields are zero (or
  @rhombus(#false)).
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_composite_type(
    tag :: llvm.DwarfTag,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~base_type: base_type = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~offset: offset = #false,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~elements: elements = #false,
    ~runtime_lang: runtime_lang :: llvm.DwarfLang = 0,
    ~enum_kind: enum_kind :: maybe(llvm.DwarfEnumKind) = #false,
    ~vtable_holder: vtable_holder = #false,
    ~template_params: template_params = #false,
    ~identifier: identifier :: Bytes || ReadableString = #"",
    ~discriminator: discriminator = #false,
    ~data_location: data_location = #false,
    ~associated: associated = #false,
    ~allocated: allocated = #false,
    ~rank: rank = #false,
    ~annotations: annotations = #false,
    ~num_extra_inhabitants: num_extra_inhabitants :: Int.in(0, 0xFFFFFFFF) = 0,
    ~specification: specification = #false,
    ~bit_stride: bit_stride = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a composite type (@tt{!DICompositeType(...)}):
  depending on its tag, a structure, class, union,
  enumeration, array, variant part, or the like, whose
  @rhombus(elements) is a tuple of its members, enumerators,
  or subranges. The @rhombus(identifier), if any, is a name
  of the type that is unique across a program (such as the
  mangled name of a C++ class), by which other nodes can
  refer to it as a string.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_subroutine_type(
    types,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~cc: cc :: llvm.DwarfCC = 0,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits the type of a subprogram
  (@tt{!DISubroutineType(...)}), whose @rhombus(types) is a
  tuple of its result type (or @rhombus(#false) for
  @tt{void}) followed by its parameters' types.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_subrange(
    ~count: count = #false,
    ~lower_bound: lower_bound = #false,
    ~upper_bound: upper_bound = #false,
    ~stride: stride = #false,
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_generic_subrange(
    ~count: count = #false,
    ~lower_bound: lower_bound = #false,
    ~upper_bound: upper_bound = #false,
    ~stride: stride = #false,
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_subrange_type(
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope = #false,
    ~base_type: base_type = #false,
    ~size: size = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~lower_bound: lower_bound = #false,
    ~upper_bound: upper_bound = #false,
    ~stride: stride = #false,
    ~bias: bias = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a subrange of an array type
  (@tt{!DISubrange(...)}), a generic one, whose bounds are
  expressions (@tt{!DIGenericSubrange(...)}), or a subrange
  type, as of Ada or Pascal (@tt{!DISubrangeType(...)}).
  Each bound is a variable, an expression, or (other than
  for a generic subrange) an integer.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_enumerator(
    name :: Bytes || ReadableString,
    value :: Int,
    ~bits: bits :: maybe(Int.in(1, 8388608)) = #false,
    ~is_unsigned: is_unsigned :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits an enumerator of an enumeration
  (@tt{!DIEnumerator(...)}), whose @rhombus(value) is an
  integer of a width, as for the numerator of a fixed-point
  type. Clang gives an enumerator the width of its
  enumeration's underlying type.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_template_type_parameter(
    type,
    ~name: name :: Bytes || ReadableString = #"",
    ~defaulted: defaulted :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_template_value_parameter(
    value,
    ~tag: tag :: llvm.DwarfTag = #'template_value_parameter,
    ~name: name :: Bytes || ReadableString = #"",
    ~type: type = #false,
    ~defaulted: defaulted :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a template type parameter
  (@tt{!DITemplateTypeParameter(...)}) or a template value
  parameter (@tt{!DITemplateValueParameter(...)}), which,
  depending on its tag, can also be a template template
  parameter or a parameter pack.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_objc_property(
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~setter: setter :: Bytes || ReadableString = #"",
    ~getter: getter :: Bytes || ReadableString = #"",
    ~attributes: attributes :: Int.in(0, 0xFFFFFFFF) = 0,
    ~type: type = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits an Objective-C property
  (@tt{!DIObjCProperty(...)}).
}

@//=============================================================================
@subsection(~tag: "llvm-debug-info-variables"){Variables, Locations, and Other Nodes}

@doc(
  method (mv :: llvm.ModuleVisitor).di_global_variable(
    ~name: name :: Bytes || ReadableString = #"",
    ~scope: scope = #false,
    ~linkage_name: linkage_name :: Bytes || ReadableString = #"",
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~type: type = #false,
    ~is_local: is_local :: Boolean = #false,
    ~is_definition: is_definition :: Boolean = #true,
    ~template_params: template_params = #false,
    ~declaration: declaration = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~annotations: annotations = #false,
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_global_variable_expression(
    var,
    expr,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a global variable (@tt{!DIGlobalVariable(...)}), or
  the pairing of one with an expression for its value or
  location (@tt{!DIGlobalVariableExpression(...)}), which is
  what a global variable has as its @rhombus("dbg")
  attachment, and what a compile unit lists among its
  globals.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_local_variable(
    scope,
    ~name: name :: Bytes || ReadableString = #"",
    ~arg: arg :: Int.in(0, 0xFFFF) = 0,
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~type: type = #false,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~annotations: annotations = #false,
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_label(
    scope,
    name :: Bytes || ReadableString,
    file,
    line :: Int.in(0, 0xFFFFFFFF),
    ~column: column :: Int.in(0, 0xFFFFFFFF) = 0,
    ~is_artificial: is_artificial :: Boolean = #false,
    ~coro_suspend_idx: coro_suspend_idx :: maybe(Int.in(0, 0xFFFFFFFF)) = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a local variable (@tt{!DILocalVariable(...)}),
  which is the parameter numbered @rhombus(arg) (from 1)
  unless @rhombus(arg) is 0, or a label
  (@tt{!DILabel(...)}).
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_location(
    scope,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~column: column :: Int.in(0, 0xFFFF) = 0,
    ~inlined_at: inlined_at = #false,
    ~is_implicit_code: is_implicit_code :: Boolean = #false,
    ~atom_group: atom_group :: Int.in(0, 0x1FFFFFFFFFFFFFFF) = 0,
    ~atom_rank: atom_rank :: Int.in(0, 7) = 0,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a source location (@tt{!DILocation(...)}) within a
  @rhombus(scope), which must be a node; the
  @rhombus(inlined_at) is the location into which the scope
  was inlined, if any. The @rhombus(atom_group) and
  @rhombus(atom_rank) are those of ``key instructions''.

  The debug location of an instruction is not such a node in
  bitcode, and is visited by
  @rhombus(llvm.FunctionVisitor.set_debug_loc) instead; but
  the @rhombus(inlined_at) of another location and the
  location of a debug record are.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_expression(
    elements :: List.of(Int.in(0, 0xFFFFFFFFFFFFFFFF)) = [],
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a DWARF expression (@tt{!DIExpression(...)}), whose
  @rhombus(elements) are its operations and their operands,
  as numbers; for instance, @tt{!DIExpression(DW_OP_constu,
  42, DW_OP_stack_value)} has the elements
  @rhombus([0x10, 42, 0x9F]).
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_imported_entity(
    tag :: llvm.DwarfTag,
    scope,
    ~entity: entity = #false,
    ~file: file = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~name: name :: Bytes || ReadableString = #"",
    ~elements: elements = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits an imported entity (@tt{!DIImportedEntity(...)}),
  such as a C++ @tt{using} declaration or directive,
  depending on its tag.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_macro(
    type :: llvm.DwarfMacinfo,
    name :: Bytes || ReadableString,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~value: value :: Bytes || ReadableString = #"",
    ~distinct: distinct :: Boolean = #false
  )
  method (mv :: llvm.ModuleVisitor).di_macro_file(
    file,
    ~type: type :: llvm.DwarfMacinfo = #'start_file,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~nodes: nodes = #false,
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a macro definition or undefinition
  (@tt{!DIMacro(...)}), or the macros of an included file
  (@tt{!DIMacroFile(...)}), whose @rhombus(nodes) is a tuple
  of them.
}

@doc(
  method (mv :: llvm.ModuleVisitor).di_assign_id()
){
  Visits an assignment ID (@tt{distinct !DIAssignID()}),
  which links stores to the debug records of the assignments
  that they implement, and is attached to the former (as
  @rhombus("DIAssignID")). It is always distinct, and has no
  fields.
}

@doc(
  method (mv :: llvm.ModuleVisitor).generic_di_node(
    tag :: llvm.DwarfTag,
    ~header: header :: Bytes || ReadableString = #"",
    ~operands: operands :: List = [],
    ~distinct: distinct :: Boolean = #false
  )
){
  Visits a node with a DWARF tag but no specialized form
  (@tt{!GenericDINode(...)}), which LLVM reserves for
  experiments. The @rhombus(operands) are metadata.
}

@//=============================================================================
@subsection(~tag: "llvm-debug-info-enums"){Flags and Enumerations}

The DWARF enumerations (@rhombus(llvm.DwarfTag, ~annot),
@rhombus(llvm.DwarfLang, ~annot),
@rhombus(llvm.DwarfLName, ~annot),
@rhombus(llvm.DwarfEncoding, ~annot), and
@rhombus(llvm.DwarfCC, ~annot)) name the constants that LLVM
23's @filepath{Dwarf.def} names, without their prefixes
(e.g., @rhombus(#'pointer_type) for
@tt{DW_TAG_pointer_type}, and @rhombus(#'C_plus_plus) for
@tt{DW_LANG_C_plus_plus}); other constants are represented
by their numbers, within the range of the field that holds
them.

@doc(
  enum llvm.DIFlag
  | ~is_a PosInt
  | private
  | protected
  | public
  | fwd_decl
  | apple_block
  | reserved_bit4
  | virtual
  | artificial
  | explicit
  | prototyped
  | objc_class_complete
  | object_pointer
  | vector
  | static_member
  | lvalue_reference
  | rvalue_reference
  | export_symbols
  | single_inheritance
  | multiple_inheritance
  | virtual_inheritance
  | introduced_virtual
  | bit_field
  | no_return
  | type_pass_by_value
  | type_pass_by_reference
  | enum_class
  | thunk
  | non_trivial
  | big_endian
  | little_endian
  | all_calls_described
  | name_is_simplified
){
  A flag of a node's @tt{flags} (a @tt{DIFlag@italic{...}}
  of textual IR, in snake case), where an unnamed bit is a
  number (its power of two). The accessibility
  (@rhombus(#'private), @rhombus(#'protected), and
  @rhombus(#'public)) and the representation of pointers to
  members (@rhombus(#'single_inheritance),
  @rhombus(#'multiple_inheritance), and
  @rhombus(#'virtual_inheritance)) are fields of two bits
  each, so a set of flags has at most one of each group;
  LLVM's @tt{DIFlagIndirectVirtualBase} is the combination
  of @rhombus(#'fwd_decl) and @rhombus(#'virtual).

  A number in a set must be one of the bits that LLVM does
  not name, other than bit 21: older versions of LLVM used
  that bit for what is now the @rhombus(#'main_subprogram)
  of @rhombus(llvm.DISPFlag, ~annot), and LLVM's reader
  moves it there. A set that breaks these rules is an error.
}

@doc(
  enum llvm.DISPFlag
  | ~is_a PosInt
  | virtual
  | pure_virtual
  | local_to_unit
  | definition
  | optimized
  | pure
  | elemental
  | recursive
  | main_subprogram
  | deleted
  | objc_direct
){
  A flag of a subprogram's @tt{spFlags} (a
  @tt{DISPFlag@italic{...}} of textual IR, in snake case),
  where, as for @rhombus(llvm.DIFlag, ~annot), an unnamed
  bit is a number.
}

@doc(
  enum llvm.DIEmissionKind
  | no_debug
  | full_debug
  | line_tables_only
  | debug_directives_only
  enum llvm.DINameTableKind
  | default
  | gnu
  | none
  | apple
){
  The kind of debug information that a compile unit emits
  (its @tt{emissionKind}), and the kind of its name table
  (its @tt{nameTableKind}).
}

@doc(
  enum llvm.DIChecksumKind
  | md5
  | sha1
  | sha256
  enum llvm.DIFixedPointKind
  | binary
  | decimal
  | rational
){
  The kind of a file's checksum (@tt{CSK_MD5},
  @tt{CSK_SHA1}, or @tt{CSK_SHA256}), and the kind of a
  fixed-point type, whose scale is 2 or 10 to the power of
  its @rhombus(factor), or its @rhombus(numerator) over its
  @rhombus(denominator).
}

@doc(
  enum llvm.DwarfMacinfo
  | ~is_a Int.in(0, 0xFFFF)
  | define
  | undef
  | start_file
  | end_file
  | vendor_ext
  enum llvm.DwarfEnumKind
  | ~is_a Int.in(0, 0xFFFFFFFE)
  | Closed
  | Open
  enum llvm.DwarfDialect
  | simt
  | tile
){
  The type of a macro (a @tt{DW_MACINFO_@italic{...}}), the
  kind of an enumeration, as of Swift (a
  @tt{DW_APPLE_ENUM_KIND_@italic{...}}), and the dialect of
  a compile unit's language (a
  @tt{DW_LLVM_LANG_DIALECT_@italic{...}}).
}

@doc(
  enum llvm.DwarfTag
  | ~is_a Int.in(0, 0xFFFF)
  | null
  | array_type
  | class_type
  | entry_point
  | enumeration_type
  | formal_parameter
  | imported_declaration
  | label
  | lexical_block
  | member
  | pointer_type
  | reference_type
  | compile_unit
  | string_type
  | structure_type
  | subroutine_type
  | typedef
  | union_type
  | unspecified_parameters
  | variant
  | common_block
  | common_inclusion
  | inheritance
  | inlined_subroutine
  | module
  | ptr_to_member_type
  | set_type
  | subrange_type
  | with_stmt
  | access_declaration
  | base_type
  | catch_block
  | const_type
  | constant
  | enumerator
  | file_type
  | friend
  | namelist
  | namelist_item
  | packed_type
  | subprogram
  | template_type_parameter
  | template_value_parameter
  | thrown_type
  | try_block
  | variant_part
  | variable
  | volatile_type
  | dwarf_procedure
  | restrict_type
  | interface_type
  | namespace
  | imported_module
  | unspecified_type
  | partial_unit
  | imported_unit
  | condition
  | shared_type
  | type_unit
  | rvalue_reference_type
  | template_alias
  | coarray_type
  | generic_subrange
  | dynamic_type
  | atomic_type
  | call_site
  | call_site_parameter
  | skeleton_unit
  | immutable_type
  | MIPS_loop
  | format_label
  | function_template
  | class_template
  | GNU_BINCL
  | GNU_EINCL
  | GNU_template_template_param
  | GNU_template_parameter_pack
  | GNU_formal_parameter_pack
  | GNU_call_site
  | GNU_call_site_parameter
  | APPLE_property
  | SUN_function_template
  | SUN_class_template
  | SUN_struct_template
  | SUN_union_template
  | SUN_indirect_inheritance
  | SUN_codeflags
  | SUN_memop_info
  | SUN_omp_child_func
  | SUN_rtti_descriptor
  | SUN_dtor_info
  | SUN_dtor
  | SUN_f90_interface
  | SUN_fortran_vax_structure
  | SUN_hi
  | LLVM_ptrauth_type
  | ALTIUM_circ_type
  | ALTIUM_mwa_circ_type
  | ALTIUM_rev_carry_type
  | ALTIUM_rom
  | LLVM_annotation
  | GHS_namespace
  | GHS_using_namespace
  | GHS_using_declaration
  | GHS_template_templ_param
  | UPC_shared_type
  | UPC_strict_type
  | UPC_relaxed
  | PGI_kanji_type
  | PGI_interface_block
  | BORLAND_property
  | BORLAND_Delphi_string
  | BORLAND_Delphi_dynamic_array
  | BORLAND_Delphi_set
  | BORLAND_Delphi_variant
){
  A DWARF tag (a @tt{DW_TAG_@italic{...}}), such as the
  @rhombus(tag) of a type.
}

@doc(
  enum llvm.DwarfLang
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | C89
  | C
  | Ada83
  | C_plus_plus
  | Cobol74
  | Cobol85
  | Fortran77
  | Fortran90
  | Pascal83
  | Modula2
  | Java
  | C99
  | Ada95
  | Fortran95
  | PLI
  | ObjC
  | ObjC_plus_plus
  | UPC
  | D
  | Python
  | OpenCL
  | Go
  | Modula3
  | Haskell
  | C_plus_plus_03
  | C_plus_plus_11
  | OCaml
  | Rust
  | C11
  | Swift
  | Julia
  | Dylan
  | C_plus_plus_14
  | Fortran03
  | Fortran08
  | RenderScript
  | BLISS
  | Kotlin
  | Zig
  | Crystal
  | C_plus_plus_17
  | C_plus_plus_20
  | C17
  | Fortran18
  | Ada2005
  | Ada2012
  | HIP
  | Assembly
  | C_sharp
  | Mojo
  | GLSL
  | GLSL_ES
  | HLSL
  | OpenCL_CPP
  | CPP_for_OpenCL
  | SYCL
  | Metal
  | Ruby
  | Move
  | Hylo
  | Mips_Assembler
  | GOOGLE_RenderScript
  | BORLAND_Delphi
){
  An unversioned DWARF source language (a
  @tt{DW_LANG_@italic{...}}), which is the
  @rhombus(language) of a compile unit (and then at most
  @rhombus(0xFFFF)) or the @rhombus(runtime_lang) of a
  composite type.
}

@doc(
  enum llvm.DwarfLName
  | ~is_a Int.in(0, 0xFFFF)
  | Ada
  | BLISS
  | C
  | C_plus_plus
  | Cobol
  | Crystal
  | D
  | Dylan
  | Fortran
  | Go
  | Haskell
  | Java
  | Julia
  | Kotlin
  | Modula2
  | Modula3
  | ObjC
  | ObjC_plus_plus
  | OCaml
  | OpenCL_C
  | Pascal
  | PLI
  | Python
  | RenderScript
  | Rust
  | Swift
  | UPC
  | Zig
  | Assembly
  | C_sharp
  | Mojo
  | GLSL
  | GLSL_ES
  | HLSL
  | OpenCL_CPP
  | CPP_for_OpenCL
  | SYCL
  | Ruby
  | Move
  | Hylo
  | HIP
  | Metal
){
  A versioned DWARF source-language name (a
  @tt{DW_LNAME_@italic{...}}, as of DWARF 6), which is the
  @rhombus(source_language_name) of a compile unit.
}

@doc(
  enum llvm.DwarfEncoding
  | ~is_a Int.in(0, 0xFFFFFFFF)
  | address
  | boolean
  | complex_float
  | float
  | signed
  | signed_char
  | unsigned
  | unsigned_char
  | imaginary_float
  | packed_decimal
  | numeric_string
  | edited
  | signed_fixed
  | unsigned_fixed
  | decimal_float
  | UTF
  | UCS
  | ASCII
  | HP_complex_float
  | HP_float128
  | HP_complex_float128
  | HP_floathpintel
  | HP_imaginary_float90
  | HP_imaginary_float128
){
  The encoding of a basic type (a @tt{DW_ATE_@italic{...}}).
}

@doc(
  enum llvm.DwarfCC
  | ~is_a Int.in(0, 0xFF)
  | normal
  | program
  | nocall
  | pass_by_reference
  | pass_by_value
  | GNU_renesas_sh
  | GNU_borland_fastcall_i386
  | BORLAND_safecall
  | BORLAND_stdcall
  | BORLAND_pascal
  | BORLAND_msfastcall
  | BORLAND_msreturn
  | BORLAND_thiscall
  | BORLAND_fastcall
  | LLVM_vectorcall
  | LLVM_Win64
  | LLVM_X86_64SysV
  | LLVM_AAPCS
  | LLVM_AAPCS_VFP
  | LLVM_IntelOclBicc
  | LLVM_SpirFunction
  | LLVM_DeviceKernel
  | LLVM_Swift
  | LLVM_PreserveMost
  | LLVM_PreserveAll
  | LLVM_X86RegCall
  | LLVM_M68kRTD
  | LLVM_PreserveNone
  | LLVM_RISCVVectorCall
  | LLVM_SwiftTail
  | LLVM_RISCVVLSCall
  | GDB_IBM_OpenCL
){
  The calling convention of a subroutine type (a
  @tt{DW_CC_@italic{...}}).
}

@section(~tag: "llvm-instructions"){Function Visitors}

@doc(
  class llvm.FunctionVisitor():
    nonfinal
  method (fv :: llvm.FunctionVisitor).finish()
){
  A @tech{visitor} for the body of a function (see
  @rhombus(llvm.ModuleVisitor.define)), whose methods this
  section describes. Each does nothing and returns
  @rhombus(#false) by default, except that
  @rhombus(llvm.FunctionVisitor.finish), which visits the
  end of the body, returns @rhombus(#void).

  As for @rhombus(llvm.ModuleVisitor, ~class), the
  annotations shown are those that the builders and text
  printer require, and the errors described are the
  builders'.

  A method for an instruction visits an instruction at the
  insertion point, and its result stands for that of the
  instruction. In a builder or text printer, it returns the
  instruction's result as an @rhombus(llvm.Value, ~annot),
  or @rhombus(#false) if there is none; an instruction has
  no result if its type would be @rhombus(#'void), as for a
  store or for a call of a function that returns
  @rhombus(#'void). Every such method accepts the following
  arguments besides those shown below:
  @itemlist(
    @item{@rhombus(~metadata), which is a map from the kinds
    of the instruction's metadata attachments (as for
    @rhombus(llvm.ModuleVisitor.attach_metadata)) to nodes,
    @rhombus({}) by default. An instruction has at most one
    attachment of each kind. Its debug location is not an
    attachment in bitcode; LLVM's reader accepts a
    @rhombus("dbg") attachment as one, however, and so does
    a builder, but only for an instruction without a debug
    location (see
    @rhombus(llvm.FunctionVisitor.set_debug_loc)); and},

    @item{if the instruction can have a result,
    @rhombus(~name), which is the result's name (a byte
    string or string), or @rhombus(#false) by default. An
    instruction without a result cannot have a name.})
}

@//=============================================================================
@subsection(~tag: "llvm-blocks"){Parameters and Blocks}

@doc(
  method (fv :: llvm.FunctionVisitor).param(index :: Nat)
){
  Returns what stands for the parameter at the
  @rhombus(index) (from 0) as an operand.
}

@doc(
  method (fv :: llvm.FunctionVisitor).block(
    name :: maybe(Bytes || ReadableString) = #false
  )
  method (fv :: llvm.FunctionVisitor).position_at_end(
    block :: llvm.Block
  )
){
  The @rhombus(llvm.FunctionVisitor.block) method adds an
  empty basic block to the end of the function (whose first
  block is its entry block), and
  @rhombus(llvm.FunctionVisitor.position_at_end) sets the
  insertion point to the end of the @rhombus(block), so that
  the instructions visited next belong to it.

  Every block must have at least one instruction, the last
  of which must be a @tech{terminator}, which no other
  instruction of the block can be.
}

@doc(
  method (fv :: llvm.FunctionVisitor).forward(type :: llvm.Type)
  method (fv :: llvm.FunctionVisitor).resolve(
    forward :: llvm.Value,
    value :: llvm.Value
  )
){
  Returns a @tech{forward reference} to a value of the
  @rhombus(type) that is visited later, or resolves one,
  respectively; the @rhombus(forward) then stands for the
  @rhombus(value), which must be of that type. A forward
  reference can be resolved only once.
}

@//=============================================================================
@subsection(~tag: "llvm-terminators"){Terminators}

A @deftech{terminator} ends a block.

@doc(
  method (fv :: llvm.FunctionVisitor).ret(value :: llvm.Value)
  method (fv :: llvm.FunctionVisitor).ret_void()
  method (fv :: llvm.FunctionVisitor).unreachable()
){
  Visits a return from the function, with the
  @rhombus(value) as its result (@tt{ret}) or without one
  (@tt{ret void}); or a marker of a point that execution
  never reaches (@tt{unreachable}), respectively.
}

@doc(
  method (fv :: llvm.FunctionVisitor).br(dest :: llvm.Block)
  method (fv :: llvm.FunctionVisitor).cond_br(
    cond :: llvm.Value,
    then :: llvm.Block,
    else :: llvm.Block
  )
){
  Visits an unconditional branch to the block
  @rhombus(dest), or a conditional branch to @rhombus(then)
  or @rhombus(else) according to the @rhombus(cond), which
  must be of type @rhombus(llvm.i1), respectively.
}

@doc(
  method (fv :: llvm.FunctionVisitor).switch(
    value :: llvm.Value,
    default :: llvm.Block,
    cases :: List.of([llvm.Value, llvm.Block]) = []
  )
){
  Visits a multiway branch. Each of the @rhombus(cases) is a
  list of an integer @tech{constant} and the block to which
  the @rhombus(value) branches if it is equal to that
  constant; a value that is equal to none of them branches
  to the @rhombus(default) block. The @rhombus(value) must
  be an integer, and each case's constant must be of the
  same type.
}

@doc(
  method (fv :: llvm.FunctionVisitor).indirect_br(
    address :: llvm.Value,
    dests :: List.of(llvm.Block)
  )
){
  Visits an indirect branch to the block at the
  @rhombus(address) (which must be a pointer), which must be
  one of the @rhombus(dests).
}

@doc(
  method (fv :: llvm.FunctionVisitor).invoke(
    type :: llvm.FunctionType,
    callee :: llvm.Value,
    args :: List.of(llvm.Value),
    normal :: llvm.Block,
    unwind :: llvm.Block,
    ~cc: cc :: llvm.CallingConv = #'ccc,
    ~attributes: attributes :: llvm.AttributeList = llvm.AttributeList(),
    ~bundles: bundles :: List.of([Bytes || ReadableString, List.of(llvm.Value)]) = []
  )
  method (fv :: llvm.FunctionVisitor).resume(value :: llvm.Value)
){
  Visits a call that can unwind, which is as for
  @rhombus(llvm.FunctionVisitor.call), but which then
  branches to the block @rhombus(normal) if the call
  returns, or to the block @rhombus(unwind) (which must
  start with a landing pad, or, for funclet-based exception
  handling, a catchswitch or cleanup pad) if it unwinds; or
  the resumption of an exception's propagation, which the
  @rhombus(value) describes (as produced by a landing pad),
  respectively.
}

@doc(
  method (fv :: llvm.FunctionVisitor).call_br(
    type :: llvm.FunctionType,
    callee :: llvm.Value,
    args :: List.of(llvm.Value),
    default :: llvm.Block,
    indirect :: List.of(llvm.Block) = [],
    ~cc: cc :: llvm.CallingConv = #'ccc,
    ~attributes: attributes :: llvm.AttributeList = llvm.AttributeList(),
    ~bundles: bundles :: List.of([Bytes || ReadableString, List.of(llvm.Value)]) = []
  )
){
  Visits a call that can branch elsewhere than to the
  following code (@tt{callbr}), which is as for
  @rhombus(llvm.FunctionVisitor.call), but which then
  branches to the block @rhombus(default), or else to one of
  the @rhombus(indirect) blocks. This corresponds to GNU C's
  @tt{asm goto}: the @rhombus(callee) is then inline
  assembly, whose constraints refer to the
  @rhombus(indirect) blocks with label constraints
  (@tt{!i}), in order. LLVM also allows a few intrinsics as
  the callee, which its verifier checks.
}

@//=============================================================================
@subsection(~tag: "llvm-operations"){Operations}

@doc(
  method (fv :: llvm.FunctionVisitor).binary(
    op :: llvm.BinaryOp,
    lhs :: llvm.Value,
    rhs :: llvm.Value,
    ~flags: flags :: Set.of(llvm.BinaryFlag) = Set{},
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{}
  )
  method (fv :: llvm.FunctionVisitor).fneg(
    value :: llvm.Value,
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{}
  )
){
  Visits a binary operation, or a floating-point negation,
  whose result has the type of its operands. The operands of
  a binary operation must have the same type, which must be
  floating-point (or a vector of floating-point numbers) if
  the @rhombus(op) is a floating-point operation, and an
  integer (or a vector of integers) otherwise; the operand
  of a negation must be floating-point.

  The flags @rhombus(#'nuw) and @rhombus(#'nsw) are allowed
  only on @rhombus(#'add), @rhombus(#'sub), @rhombus(#'mul),
  and @rhombus(#'shl); @rhombus(#'exact) only on
  @rhombus(#'udiv), @rhombus(#'sdiv), @rhombus(#'lshr), and
  @rhombus(#'ashr); @rhombus(#'disjoint) only on
  @rhombus(#'or); and fast-math flags only on floating-point
  operations.
}

@doc(
  method (fv :: llvm.FunctionVisitor).cast(
    op :: llvm.CastOp,
    value :: llvm.Value,
    type :: llvm.Type,
    ~flags: flags :: Set.of(llvm.CastFlag) = Set{},
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{}
  )
){
  Visits a conversion of the @rhombus(value) to the
  @rhombus(type), which is the type of the result.

  The @rhombus(op) must be able to convert between the types
  (unlike a @rhombus(#'zext) to a narrower type, for
  instance). The flags @rhombus(#'nuw) and @rhombus(#'nsw)
  are allowed only on @rhombus(#'trunc), @rhombus(#'nneg)
  only on @rhombus(#'zext) and @rhombus(#'uitofp), and
  fast-math flags only on @rhombus(#'uitofp),
  @rhombus(#'sitofp), @rhombus(#'fptrunc), and
  @rhombus(#'fpext).
}

@doc(
  method (fv :: llvm.FunctionVisitor).icmp(
    pred :: llvm.ICmpPredicate,
    lhs :: llvm.Value,
    rhs :: llvm.Value,
    ~samesign: samesign :: Boolean = #false
  )
  method (fv :: llvm.FunctionVisitor).fcmp(
    pred :: llvm.FCmpPredicate,
    lhs :: llvm.Value,
    rhs :: llvm.Value,
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{}
  )
){
  Visits a comparison of integers (or pointers) or of
  floating-point numbers, respectively, by the predicate
  @rhombus(pred). The operands must have the same type,
  which must be an integer or pointer (or a vector of them)
  for the former, and floating-point (or a vector) for the
  latter. The result is an @rhombus(llvm.i1), or a vector of
  them if the operands are vectors.
}

@doc(
  method (fv :: llvm.FunctionVisitor).select(
    cond :: llvm.Value,
    then :: llvm.Value,
    else :: llvm.Value,
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{}
  )
){
  Visits a choice between the values @rhombus(then) and
  @rhombus(else) according to the @rhombus(cond), which must
  be an @rhombus(llvm.i1) (or a vector of them, to choose
  elementwise). The @rhombus(then) and @rhombus(else) must
  have the same type, which is the type of the result.

  Fast-math flags are allowed only on a select whose type is
  floating-point, as LLVM's @tt{FPMathOperator} defines it
  (i.e., a floating-point type, a vector of one, a possibly
  nested array of either, or an unnamed struct whose
  elements are all of the same such scalar or vector type).
  The same applies to the fast-math flags of a phi or call.
}

@doc(
  method (fv :: llvm.FunctionVisitor).phi(
    type :: llvm.Type,
    incoming :: List.of([llvm.Value, llvm.Block]) = [],
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{}
  )
){
  Visits a choice among the @rhombus(incoming) values. Each
  is given as a list of the value, which must be of the
  @rhombus(type), and the predecessor block from which
  control arrives when it is chosen. The result is of the
  @rhombus(type). A builder can also add incoming values
  later, with @rhombus(llvm.FunctionBuilder.add_incoming).
}

@doc(
  method (fv :: llvm.FunctionVisitor).freeze(value :: llvm.Value)
){
  Visits a use of the @rhombus(value), or else of an
  arbitrary but fixed value of its type if the
  @rhombus(value) is @tt{undef} or @tt{poison}
  (@tt{freeze}).
}

@//=============================================================================
@subsection(~tag: "llvm-memory"){Memory}

@doc(
  method (fv :: llvm.FunctionVisitor).alloca(
    type :: llvm.Type,
    ~count: count :: maybe(llvm.Value) = #false,
    ~align: align :: maybe(llvm.Alignment) = #false,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~inalloca: inalloca :: Boolean = #false,
    ~swifterror: swifterror :: Boolean = #false
  )
){
  Visits an allocation of space on the stack for
  @rhombus(count) values of the @rhombus(type) (or for one,
  if the @rhombus(count) is @rhombus(#false)), which
  produces a pointer in the @rhombus(addrspace). The
  @rhombus(count) must be an integer. Without an
  @rhombus(align)ment, which then defaults to that of the
  @rhombus(type), the type must have a size (i.e., it cannot
  be or contain an opaque struct, for instance).
}

@doc(
  method (fv :: llvm.FunctionVisitor).load(
    type :: llvm.Type,
    ptr :: llvm.Value,
    ~align: align :: maybe(llvm.Alignment) = #false,
    ~volatile: volatile :: Boolean = #false,
    ~ordering: ordering :: llvm.Ordering = #'not_atomic,
    ~syncscope: syncscope :: String = ""
  )
  method (fv :: llvm.FunctionVisitor).store(
    value :: llvm.Value,
    ptr :: llvm.Value,
    ~align: align :: maybe(llvm.Alignment) = #false,
    ~volatile: volatile :: Boolean = #false,
    ~ordering: ordering :: llvm.Ordering = #'not_atomic,
    ~syncscope: syncscope :: String = ""
  )
){
  Visits a load of a value of the @rhombus(type) from the
  address @rhombus(ptr), or a store of the @rhombus(value)
  there, respectively; the @rhombus(ptr) must be a pointer.
  The access is atomic iff the @rhombus(ordering) is not
  @rhombus(#'not_atomic), and the @rhombus(syncscope) names
  its synchronization scope, where @rhombus("") is the
  system scope (the default in textual IR) and
  @rhombus("singlethread") is the single-thread scope.

  The type of the value that is loaded or stored cannot be
  @rhombus(#'void), @rhombus(#'label), @rhombus(#'metadata),
  @rhombus(#'token), @rhombus(#'x86_amx), or a function
  type, and it must have a size unless there is an
  @rhombus(align)ment, as for
  @rhombus(llvm.FunctionVisitor.alloca). An atomic access
  must have an @rhombus(align)ment, and its
  @rhombus(ordering) cannot be @rhombus(#'release) or
  @rhombus(#'acq_rel) for a load, nor @rhombus(#'acquire) or
  @rhombus(#'acq_rel) for a store; a non-atomic access must
  have the @rhombus(syncscope) @rhombus("").
}

@doc(
  method (fv :: llvm.FunctionVisitor).fence(
    ordering :: llvm.Ordering,
    ~syncscope: syncscope :: String = ""
  )
){
  Visits a memory fence, whose @rhombus(ordering) must be
  @rhombus(#'acquire), @rhombus(#'release),
  @rhombus(#'acq_rel), or @rhombus(#'seq_cst), and whose
  @rhombus(syncscope) is as for
  @rhombus(llvm.FunctionVisitor.load).
}

@doc(
  method (fv :: llvm.FunctionVisitor).cmpxchg(
    ptr :: llvm.Value,
    cmp :: llvm.Value,
    new :: llvm.Value,
    success :: llvm.Ordering,
    failure :: llvm.Ordering,
    ~weak: weak :: Boolean = #false,
    ~volatile: volatile :: Boolean = #false,
    ~syncscope: syncscope :: String = "",
    ~align: align :: maybe(llvm.Alignment) = #false
  )
){
  Visits an atomic compare-and-exchange, which compares the
  value at the address @rhombus(ptr) to @rhombus(cmp) and
  replaces it with @rhombus(new) if they are equal, where
  @rhombus(new) must be of the type of @rhombus(cmp). The
  result is a literal struct of the loaded value and an
  @rhombus(llvm.i1) that indicates success (i.e., of type
  @tt{{ @italic{T}, i1 }}).

  Neither ordering can be @rhombus(#'not_atomic) or
  @rhombus(#'unordered), and the @rhombus(failure) ordering
  cannot be @rhombus(#'release) or @rhombus(#'acq_rel),
  either.
}

@doc(
  method (fv :: llvm.FunctionVisitor).atomic_rmw(
    op :: llvm.RmwOp,
    ptr :: llvm.Value,
    value :: llvm.Value,
    ordering :: llvm.Ordering,
    ~volatile: volatile :: Boolean = #false,
    ~syncscope: syncscope :: String = "",
    ~align: align :: maybe(llvm.Alignment) = #false,
    ~elementwise: elementwise :: Boolean = #false
  )
){
  Visits an atomic read-modify-write, which replaces the
  value at the address @rhombus(ptr) with the result of the
  @rhombus(op) on it and the @rhombus(value), and which
  produces the original value (of the type of
  @rhombus(value)). The @rhombus(elementwise) flag
  (@tt{elementwise} in textual IR) makes an operation on a
  vector atomic only for each element. The
  @rhombus(ordering) cannot be @rhombus(#'not_atomic) or
  @rhombus(#'unordered).
}

@doc(
  method (fv :: llvm.FunctionVisitor).gep(
    source_type :: llvm.Type,
    base :: llvm.Value,
    indices :: List.of(llvm.Value),
    ~flags: flags :: Set.of(llvm.GepFlag) = Set{}
  )
){
  Visits an address computation (@tt{getelementptr}) from
  the @rhombus(base) pointer, by the @rhombus(indices) into
  the @rhombus(source_type). The result is a pointer in the
  address space of the @rhombus(base), or a vector of such
  pointers if the @rhombus(base) or any index is a vector.

  The @rhombus(indices) must be integers (or vectors of
  them), and those after the first must lead to an element
  of the @rhombus(source_type), where an index into a struct
  must be a constant @tt{i32} (or a vector of equal ones)
  that is less than the number of its elements.
}

@//=============================================================================
@subsection(~tag: "llvm-calls"){Calls and Exceptions}

@doc(
  method (fv :: llvm.FunctionVisitor).call(
    type :: llvm.FunctionType,
    callee :: llvm.Value,
    args :: List.of(llvm.Value),
    ~cc: cc :: llvm.CallingConv = #'ccc,
    ~attributes: attributes :: llvm.AttributeList = llvm.AttributeList(),
    ~tail: tail :: llvm.TailKind = #'none,
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{},
    ~bundles: bundles :: List.of([Bytes || ReadableString, List.of(llvm.Value)]) = []
  )
  enum llvm.TailKind
  | none
  | tail
  | musttail
  | notail
){
  Visits a call of the @rhombus(callee), which must be a
  pointer (or the result of
  @rhombus(llvm.ModuleVisitor.inline_asm)), as a function of
  the @rhombus(type), with the @rhombus(args); the result
  has the @rhombus(type)'s result type. There must be
  exactly one argument for each parameter of the
  @rhombus(type), or at least as many arguments as
  parameters if the @rhombus(type) is variadic; each
  argument must be of the corresponding parameter's type,
  and an argument for a parameter of type
  @rhombus(#'metadata) must be the result of
  @rhombus(llvm.FunctionVisitor.metadata_value). The
  @rhombus(cc) is the calling convention, the
  @rhombus(attributes) are those of the call site, and the
  @rhombus(tail) is the call's tail-call marker (if any).
  The @rhombus(fast_math) flags are allowed only for a
  floating-point result type, as described for
  @rhombus(llvm.FunctionVisitor.select).

  Each of the @rhombus(bundles) is an operand bundle (as in
  @tt{[ "deopt"(i32 1) ]}), given as a list of its tag and a
  list of its inputs, which can include metadata. A call or
  invoke within a funclet (see @secref("llvm-funclets")) has
  a @rhombus(#"funclet") bundle, whose input is the
  funclet's pad.

  @margin_note{Metadata as a variadic argument is best
  avoided: LLVM writes it as if it were a value, in a way
  that its reader can tell apart only by comparing the
  metadata's ID to the call's. A module builder fails to
  finish a module in which LLVM would read such an argument
  as a value instead.}
}

@doc(
  method (fv :: llvm.FunctionVisitor).metadata_value(metadata)
){
  Visits metadata as an operand (@tt{metadata ...} in
  textual IR), which is a string, a node, a @tech{constant},
  or @deftech{function-local metadata}: a parameter or the
  result of an instruction (as in @tt{metadata i32 %x}), or
  the result of @rhombus(llvm.FunctionVisitor.di_arg_list).
  It can only be an argument of a call, as is common for
  intrinsics, or an input of an operand bundle.
}

@doc(
  method (fv :: llvm.FunctionVisitor).va_arg(
    type :: llvm.Type,
    list :: llvm.Value
  )
){
  Visits a retrieval of the next variadic argument, of the
  @rhombus(type), from the @tt{va_list} at the
  @rhombus(list).
}

@doc(
  method (fv :: llvm.FunctionVisitor).landing_pad(
    type :: llvm.Type,
    clauses :: List.of([matching(#'catch || #'filter), llvm.Value]) = [],
    ~cleanup: cleanup :: Boolean = #false
  )
){
  Visits the landing pad at the start of a block to which an
  @rhombus(llvm.FunctionVisitor.invoke) unwinds, which
  produces a value of the @rhombus(type) that describes the
  exception. Each of the @rhombus(clauses) is a list of its
  kind, which is that of a @tt{catch} or @tt{filter} clause
  in textual IR, and its value; and @rhombus(cleanup)
  corresponds to the @tt{cleanup} keyword.
}

@//=============================================================================
@subsection(~tag: "llvm-funclets"){Funclet-Based Exception Handling}

The instructions in this section implement exception
handling with @deftech{funclets}, as on Windows (with the
personalities @tt{__CxxFrameHandler3} and
@tt{__C_specific_handler}, for example), in contrast to the
landing pads of other platforms: each handler and cleanup is
a region of a function that starts with a pad, which the
personality may run as a function of its own. A pad produces
a value of type @rhombus(#'token), which instructions in the
funclet refer to: the catchret or cleanupret that leaves it,
a nested pad or catchswitch (as its @rhombus(parent)), and
the @rhombus(#"funclet") operand bundles of calls and
invokes within it.

The @rhombus(parent) of an instruction that is not within a
funclet is @tt{none}; that is, the result of
@rhombus(llvm.ModuleVisitor.null) for the type
@rhombus(#'token). An @rhombus(unwind) of @rhombus(#false)
corresponds to @tt{unwind to caller}. A @rhombus(parent) or
@rhombus(pad) must be of type @rhombus(#'token); LLVM's
verifier checks the rest (that each refers to the right kind
of instruction, for instance).

@doc(
  method (fv :: llvm.FunctionVisitor).catch_switch(
    parent :: llvm.Value,
    handlers :: List.of(llvm.Block),
    ~unwind: unwind :: maybe(llvm.Block) = #false
  )
){
  Visits a @tech{terminator} that dispatches an exception to
  one of the @rhombus(handlers) (each a block that starts
  with a catch pad), or else unwinds to the block
  @rhombus(unwind) (or to the caller), which produces a
  @rhombus(#'token) for the handlers' pads to refer to. This
  corresponds to @tt{catchswitch within @italic{parent}
  [label @italic{handler}, ...] unwind @italic{...}} in
  textual IR.
}

@doc(
  method (fv :: llvm.FunctionVisitor).catch_pad(
    parent :: llvm.Value,
    args :: List.of(llvm.Value) = []
  )
  method (fv :: llvm.FunctionVisitor).cleanup_pad(
    parent :: llvm.Value,
    args :: List.of(llvm.Value) = []
  )
){
  Visits the pad at the start of a handler's funclet or of a
  cleanup's funclet, respectively, which produces a
  @rhombus(#'token). The @rhombus(parent) of a catch pad is
  its catchswitch, and that of a cleanup pad is the
  enclosing pad (or @tt{none}); the @rhombus(args) are for
  the personality, which interprets them (e.g., as a type
  descriptor, flags, and the address of the exception
  object's variable, for @tt{__CxxFrameHandler3}).
}

@doc(
  method (fv :: llvm.FunctionVisitor).catch_ret(
    pad :: llvm.Value,
    dest :: llvm.Block
  )
  method (fv :: llvm.FunctionVisitor).cleanup_ret(
    pad :: llvm.Value,
    ~unwind: unwind :: maybe(llvm.Block) = #false
  )
){
  Visits a @tech{terminator} that leaves the funclet of a
  catch pad (its @rhombus(pad)) for the block
  @rhombus(dest), which ends the handling of the exception
  (@tt{catchret from @italic{pad} to label @italic{dest}});
  or that leaves the funclet of a cleanup pad, which
  continues the exception's propagation by unwinding to the
  block @rhombus(unwind) (or to the caller), respectively.
}

@//=============================================================================
@subsection(~tag: "llvm-aggregates"){Aggregates and Vectors}

@doc(
  method (fv :: llvm.FunctionVisitor).extract_value(
    agg :: llvm.Value,
    indices :: List.of(Nat)
  )
  method (fv :: llvm.FunctionVisitor).insert_value(
    agg :: llvm.Value,
    value :: llvm.Value,
    indices :: List.of(Nat)
  )
){
  Visits an extraction of the element of the struct or array
  @rhombus(agg) at the path @rhombus(indices), or a copy of
  @rhombus(agg) in which that element is replaced by the
  @rhombus(value), respectively. The @rhombus(indices) must
  be nonempty and valid for the type of @rhombus(agg) (where
  no element along the path can be a vector), and the
  @rhombus(value) must have the type of the element.
}

@doc(
  method (fv :: llvm.FunctionVisitor).extract_element(
    vec :: llvm.Value,
    index :: llvm.Value
  )
  method (fv :: llvm.FunctionVisitor).insert_element(
    vec :: llvm.Value,
    value :: llvm.Value,
    index :: llvm.Value
  )
){
  Visits an extraction of the element of the vector
  @rhombus(vec) at the @rhombus(index), or a copy of
  @rhombus(vec) in which that element is replaced by the
  @rhombus(value) (which must be of the vector's element
  type), respectively. The @rhombus(index) must be an
  integer (of any width).
}

@doc(
  method (fv :: llvm.FunctionVisitor).shuffle_vector(
    v1 :: llvm.Value,
    v2 :: llvm.Value,
    mask :: List.of(maybe(Nat))
  )
){
  Visits a vector of the elements of the vectors
  @rhombus(v1) and @rhombus(v2) (which must be of the same
  type) chosen by the @rhombus(mask), whose elements are
  indices into their concatenation, or @rhombus(#false) for
  @tt{poison}. The result has the element type of
  @rhombus(v1), the length of the @rhombus(mask), and is
  scalable iff @rhombus(v1) is.

  The @rhombus(mask) must be nonempty, and its elements less
  than 2@superscript{31}; moreover, if @rhombus(v1) is
  scalable, its elements must be all @rhombus(0) or all
  @rhombus(#false), since only those masks can be written
  for scalable vectors. (Decoding fails with an error for a
  mask that is a splat of more than 2@superscript{20}
  elements.)
}

@//=============================================================================
@subsection(~tag: "llvm-debug"){Debug Locations and Records}

An instruction can have a debug location, and debug records
that precede it, which are the form of debug information
about variables that LLVM uses instead of calls to
intrinsics such as @tt{llvm.dbg.value}. Both refer to the
nodes of debug information (see @secref("llvm-debug-info"));
that these are of the right kinds is left to LLVM's
verifier.

@doc(
  method (fv :: llvm.FunctionVisitor).set_debug_loc(
    line :: Int.in(0, 0xFFFFFFFF),
    column :: Int.in(0, 0xFFFF),
    scope :: llvm.Metadata,
    ~inlined_at: inlined_at :: maybe(llvm.Metadata) = #false,
    ~implicit_code: implicit_code :: Boolean = #false,
    ~atom_group: atom_group :: Int.in(0, 0x1FFFFFFFFFFFFFFF) = 0,
    ~atom_rank: atom_rank :: Int.in(0, 7) = 0
  )
  method (fv :: llvm.FunctionVisitor).clear_debug_loc()
){
  Sets the debug location of the instructions that are
  visited from then on (as in @tt{!dbg !DILocation(...)}),
  until it is set again or cleared, much as
  @tt{SetCurrentDebugLocation} does for LLVM's
  @tt{IRBuilder}. The arguments are as for
  @rhombus(llvm.ModuleVisitor.di_location), and are limited
  to the sizes in which LLVM keeps them.

  Bitcode writes the location of an instruction as the
  fields of a record, rather than as a node, and LLVM's
  reader makes a uniqued @tt{DILocation} of them; whether it
  was a distinct one is therefore not preserved (even by
  LLVM).
}

@doc(
  method (fv :: llvm.FunctionVisitor).dbg_value(
    value,
    variable :: llvm.Metadata,
    expression :: llvm.Metadata,
    location :: llvm.Metadata
  )
  method (fv :: llvm.FunctionVisitor).dbg_declare(
    value,
    variable :: llvm.Metadata,
    expression :: llvm.Metadata,
    location :: llvm.Metadata
  )
  method (fv :: llvm.FunctionVisitor).dbg_declare_value(
    value,
    variable :: llvm.Metadata,
    expression :: llvm.Metadata,
    location :: llvm.Metadata
  )
  method (fv :: llvm.FunctionVisitor).dbg_assign(
    value,
    variable :: llvm.Metadata,
    expression :: llvm.Metadata,
    assign_id :: llvm.Metadata,
    address,
    address_expression :: llvm.Metadata,
    location :: llvm.Metadata
  )
  method (fv :: llvm.FunctionVisitor).dbg_label(
    label :: llvm.Metadata,
    location :: llvm.Metadata
  )
){
  Visits a @deftech{debug record}, which describes a source
  variable or label at the point of the instruction that is
  visited next. The methods correspond to @tt{#dbg_value},
  @tt{#dbg_declare}, @tt{#dbg_declare_value},
  @tt{#dbg_assign}, and @tt{#dbg_label} in textual IR,
  respectively, with their operands in the same order. The
  @rhombus(value) and @rhombus(address) are values or
  metadata, as for
  @rhombus(llvm.FunctionVisitor.metadata_value) (typically a
  parameter, the result of an instruction, a
  @tech{constant}, or a list from
  @rhombus(llvm.FunctionVisitor.di_arg_list)), and the
  others are nodes: a @tt{DILocalVariable},
  @tt{DIExpression}s, a @tt{DIAssignID}, a @tt{DILabel}, and
  a @tt{DILocation} in valid IR.

  Since bitcode has a debug record after the instruction
  that it precedes, a record can refer to the result of that
  instruction, which it does through a @tech{forward
  reference}.
}

@doc(
  method (fv :: llvm.FunctionVisitor).di_arg_list(
    args :: List.of(llvm.Value)
  )
){
  Visits a list of values as metadata
  (@tt{!DIArgList(...)}), which serves as the location of a
  @tech{debug record} whose variable is computed from
  several values. It is @tech{function-local metadata},
  which cannot be an element of a node.
}

@//=============================================================================
@subsection(~tag: "llvm-instruction-enums"){Enumerations}

@doc(
  enum llvm.BinaryOp
  | add
  | sub
  | mul
  | udiv
  | sdiv
  | urem
  | srem
  | shl
  | lshr
  | ashr
  | and
  | or
  | xor
  | fadd
  | fsub
  | fmul
  | fdiv
  | frem
  enum llvm.BinaryFlag
  | nuw
  | nsw
  | exact
  | disjoint
){
  A binary operation of
  @rhombus(llvm.FunctionVisitor.binary) or
  @rhombus(llvm.ModuleVisitor.const_binary), where the last
  five are the floating-point operations, and its flags.
}

@doc(
  enum llvm.CastOp
  | trunc
  | zext
  | sext
  | fptoui
  | fptosi
  | uitofp
  | sitofp
  | fptrunc
  | fpext
  | ptrtoint
  | inttoptr
  | bitcast
  | addrspacecast
  | ptrtoaddr
  enum llvm.CastFlag
  | nuw
  | nsw
  | nneg
){
  A cast operation of @rhombus(llvm.FunctionVisitor.cast) or
  @rhombus(llvm.ModuleVisitor.const_cast), and its flags.
}

@doc(
  enum llvm.FastMathFlag
  | reassoc
  | nnan
  | ninf
  | nsz
  | arcp
  | contract
  | afn
){
  A fast-math flag; the @tt{fast} keyword of textual IR
  stands for all of them.
}

@doc(
  enum llvm.GepFlag
  | inbounds
  | nusw
  | nuw
){
  A flag of @rhombus(llvm.FunctionVisitor.gep) or
  @rhombus(llvm.ModuleVisitor.const_gep). LLVM considers
  @rhombus(#'inbounds) to imply @rhombus(#'nusw), so
  @rhombus(llvm.decode) never gives both.
}

@doc(
  enum llvm.ICmpPredicate
  | eq
  | ne
  | ugt
  | uge
  | ult
  | ule
  | sgt
  | sge
  | slt
  | sle
  enum llvm.FCmpPredicate
  | false
  | oeq
  | ogt
  | oge
  | olt
  | ole
  | one
  | ord
  | uno
  | ueq
  | ugt
  | uge
  | ult
  | ule
  | une
  | true
){
  The predicate of @rhombus(llvm.FunctionVisitor.icmp) or
  @rhombus(llvm.FunctionVisitor.fcmp), respectively.
}

@doc(
  enum llvm.Ordering
  | not_atomic
  | unordered
  | monotonic
  | acquire
  | release
  | acq_rel
  | seq_cst
){
  The ordering of an atomic memory operation, or
  @rhombus(#'not_atomic) for a memory access that is not
  atomic.
}

@doc(
  enum llvm.RmwOp
  | xchg
  | add
  | sub
  | and
  | nand
  | or
  | xor
  | max
  | min
  | umax
  | umin
  | fadd
  | fsub
  | fmax
  | fmin
  | uinc_wrap
  | udec_wrap
  | usub_cond
  | usub_sat
  | fmaximum
  | fminimum
  | fmaximumnum
  | fminimumnum
){
  The operation of
  @rhombus(llvm.FunctionVisitor.atomic_rmw).
}

@//=============================================================================
@section(~tag: "llvm-types"){Types}

Types are plain data, which compare with @rhombus(==), and
whose constructors fail with an error for a type that LLVM
does not allow.

@doc(
  annot.macro 'llvm.Type'
){
  Satisfied by a type: an @rhombus(llvm.IntType, ~class),
  @rhombus(llvm.ByteType, ~class),
  @rhombus(llvm.PtrType, ~class),
  @rhombus(llvm.FunctionType, ~class),
  @rhombus(llvm.StructType, ~class),
  @rhombus(llvm.ArrayType, ~class),
  @rhombus(llvm.VectorType, ~class),
  @rhombus(llvm.TargetExtType, ~class), or
  @rhombus(llvm.PrimitiveType, ~annot).
}

@doc(
  enum llvm.PrimitiveType
  | void
  | half
  | bfloat
  | float
  | double
  | x86_fp80
  | fp128
  | ppc_fp128
  | label
  | metadata
  | token
  | x86_amx
  enum llvm.FloatType
  | half
  | bfloat
  | float
  | double
  | x86_fp80
  | fp128
  | ppc_fp128
){
  The types that have no parameters, each named as in
  textual IR, and the floating-point types among them,
  respectively.

  The type @rhombus(#'x86_amx) is that of an AMX tile
  register on x86, which only a few intrinsics take or
  return. It can be an element of a struct, but not of an
  array or vector, nor the type of a global variable or of a
  value that is loaded or stored; it has no zero value (see
  @rhombus(llvm.ModuleVisitor.null)) either.
}

@doc(
  class llvm.IntType(bits :: Int.in(1, 8388608))
  def llvm.i1 :: llvm.IntType = llvm.IntType(1)
  def llvm.i8 :: llvm.IntType = llvm.IntType(8)
  def llvm.i16 :: llvm.IntType = llvm.IntType(16)
  def llvm.i32 :: llvm.IntType = llvm.IntType(32)
  def llvm.i64 :: llvm.IntType = llvm.IntType(64)
){
  An integer type of the given width (@tt{i@italic{bits}}),
  which is at most 2@superscript{23}, as in LLVM; and the
  most common integer types.
}

@doc(
  class llvm.ByteType(bits :: Int.in(1, 8388608))
){
  A byte type of the given width (@tt{b@italic{bits}}),
  which, as for @rhombus(llvm.IntType, ~class), is at most
  2@superscript{23}. A value of a byte type is raw memory:
  each of its bits is an integer bit, part of a pointer, or
  poison, so that a program can copy memory (e.g., to lower
  @tt{memcpy} to a load and a store) without knowing what
  the memory holds. Only the integer values of a byte type
  have constants (see @rhombus(llvm.ModuleVisitor.byte)).
}

@doc(
  class llvm.PtrType(addrspace :: Int.in(0, 0xFFFFFF) = 0)
  def llvm.ptr :: llvm.PtrType = llvm.PtrType()
){
  The (opaque) pointer type of an address space (@tt{ptr} or
  @tt{ptr addrspace(@italic{n})}), and that of address space
  @rhombus(0).
}

@doc(
  class llvm.FunctionType(
    ret :: llvm.Type,
    params :: List.of(llvm.Type) = [],
    ~vararg: vararg :: Boolean = #false)
){
  A function type, with the result type @rhombus(ret) and
  the parameter types @rhombus(params), followed by variadic
  arguments iff @rhombus(vararg) is @rhombus(#true). The
  result type cannot be @rhombus(#'label),
  @rhombus(#'metadata), or a function type, and a parameter
  type cannot be @rhombus(#'void), @rhombus(#'label), or a
  function type.
}

@doc(
  class llvm.StructType(
    elements :: maybe(List.of(llvm.Type)) = [],
    ~packed: packed :: Boolean = #false,
    ~name: name :: maybe(Bytes || ReadableString) = #false)
){
  A struct type (@tt{{ ... }}, or @tt{<{ ... }>} when
  @rhombus(packed)). An element type can be anything other
  than @rhombus(#'void), @rhombus(#'label),
  @rhombus(#'metadata), @rhombus(#'token), or a function
  type.

  Without a @rhombus(name), it is a literal struct type,
  which is the same as any other with the same
  @rhombus(elements) and @rhombus(packed). With one, it is
  an identified struct type (@tt{%@italic{name}} in textual
  IR), which is distinct from any type of another name, even
  one with the same elements. The type nevertheless includes
  its definition, so that a program that needs to refer to
  the type again keeps the instance (or constructs an equal
  one), and there is no need to declare it separately. A
  module cannot have different types of the same name;
  adding the second is an error. A struct cannot contain
  itself, other than by way of a pointer, which does not say
  what it points to.

  If the @rhombus(elements) are @rhombus(#false), the type
  is an opaque struct (@tt{%@italic{name} = type opaque}),
  which cannot be @rhombus(packed). LLVM also allows opaque
  structs without names, which this library considers to be
  all the same.
}

@doc(
  class llvm.ArrayType(length :: Nat, element :: llvm.Type)
  class llvm.VectorType(
    length :: PosInt,
    element :: llvm.IntType || llvm.PtrType || llvm.FloatType
      || llvm.ByteType || llvm.TargetExtType,
    ~scalable: scalable :: Boolean = #false)
){
  An array type (@tt{[@italic{length} x @italic{element}]}),
  whose @rhombus(element) type is as for
  @rhombus(llvm.StructType, ~class) but cannot be
  @rhombus(#'x86_amx), and a vector type
  (@tt{<@italic{length} x @italic{element}>}, or @tt{<vscale
  x @italic{length} x @italic{element}>} when
  @rhombus(scalable)), whose @rhombus(length) must be less
  than 2@superscript{32}. A scalable vector has a multiple
  of @rhombus(length) elements, which is fixed only at run
  time.

  The @rhombus(element) of a vector can be a target
  extension type only if LLVM allows that type in vectors
  (as described for @rhombus(llvm.TargetExtType, ~class));
  the constructor fails with an error otherwise.
}

@doc(
  class llvm.TargetExtType(
    name :: String,
    types :: List.of(llvm.Type) = [],
    ints :: List.of(Int.in(0, 0xFFFFFFFF)) = [])
){
  A target extension type (@tt{target("@italic{name}", ...)}
  in textual IR), which a target defines, with the type
  parameters @rhombus(types) and the (unsigned, 32-bit)
  integer parameters @rhombus(ints). Two such types are the
  same iff their names and parameters are.

  LLVM treats a target extension type as opaque, except that
  it gives the types of some names properties, which this
  library mirrors as LLVM 23 defines them: a type has a
  @tt{zeroinitializer} (see
  @rhombus(llvm.ModuleVisitor.null)) only if its name is
  @tt{aarch64.svcount}, @tt{riscv.vector.tuple},
  @tt{wasm.funcref}, @tt{wasm.externref}, or one that starts
  with @tt{spirv.} (other than @tt{spirv.Image},
  @tt{spirv.SignedImage}, @tt{spirv.Type},
  @tt{spirv.IntegralConstant}, @tt{spirv.Literal}, and
  @tt{spirv.Padding}); only @tt{llvm.test.vectorelement} can
  be an element of a vector; and only @tt{aarch64.svcount}
  and @tt{riscv.vector.tuple} are scalable, as for
  @rhombus(llvm.ModuleVisitor.const_gep). A type of any
  other name has none of these properties.

  LLVM also requires the types of some names to have
  particular numbers of parameters: @tt{aarch64.svcount} has
  none, @tt{riscv.vector.tuple} one type and one integer,
  @tt{amdgcn.named.barrier} one integer and no types, and
  @tt{amdgpu.stridemark} at most one integer and no types.
  The constructor fails with an error otherwise.

  @margin_note{Since the properties of a target extension
  type are particular to a version of LLVM, a module builder
  may accept a use of a type unknown to this library that a
  newer LLVM rejects, or reject one that it would accept.}
}

@//=============================================================================
@section(~tag: "llvm-attributes"){Attributes}

@doc(
  class llvm.AttributeList(
    ~function: function :: Set.of(llvm.Attribute) = Set{},
    ~ret: ret :: Set.of(llvm.Attribute) = Set{},
    ~params: params :: List.of(Set.of(llvm.Attribute)) = [])
  property (attrs :: llvm.AttributeList).is_empty :: Boolean
){
  The attributes of a function (or a call), of its result,
  and of each of its parameters (or arguments), in order.
  The constructor drops trailing empty sets from
  @rhombus(params), so that equal attribute lists compare
  equal; a parameter without a set has no attributes. The
  @rhombus(llvm.AttributeList.is_empty) property reports
  whether there are no attributes at all.

  Within a set, no two attributes can have the same kind
  (or, for string attributes, the same key).
}

@doc(
  annot.macro 'llvm.Attribute'
){
  Satisfied by an attribute, which is an
  @rhombus(llvm.AttrKind, ~annot) (for an attribute that is
  only a kind, such as @tt{nounwind}), an
  @rhombus(llvm.IntAttr, ~class), an
  @rhombus(llvm.StringAttr, ~class), an
  @rhombus(llvm.TypeAttr, ~class), an
  @rhombus(llvm.RangeAttr, ~class), or an
  @rhombus(llvm.RangeListAttr, ~class).

  A module builder fails with an error if an attribute's
  kind does not belong to its form; more specifically, the
  kind of an @rhombus(llvm.IntAttr, ~class) must be one of
  @rhombus(#'align), @rhombus(#'alignstack),
  @rhombus(#'allockind), @rhombus(#'allocsize),
  @rhombus(#'captures), @rhombus(#'dead_on_return),
  @rhombus(#'denormal_fpenv), @rhombus(#'dereferenceable),
  @rhombus(#'dereferenceable_or_null), @rhombus(#'memory),
  @rhombus(#'nofpclass), @rhombus(#'uwtable), and
  @rhombus(#'vscale_range); that of an
  @rhombus(llvm.TypeAttr, ~class) must be one of
  @rhombus(#'byval), @rhombus(#'byref),
  @rhombus(#'elementtype), @rhombus(#'inalloca),
  @rhombus(#'preallocated), and @rhombus(#'sret); that of an
  @rhombus(llvm.RangeAttr, ~class) must be
  @rhombus(#'range); that of an
  @rhombus(llvm.RangeListAttr, ~class) must be
  @rhombus(#'initializes); and a kind alone must be none of
  those, except that it can be @rhombus(#'byval),
  @rhombus(#'sret), @rhombus(#'inalloca),
  @rhombus(#'uwtable), or @rhombus(#'dead_on_return), which
  LLVM's reader upgrades. A kind that is a number is not
  checked.
}

@doc(
  class llvm.IntAttr(kind :: llvm.AttrKind, value :: Nat)
){
  An attribute with an integer argument, by its
  @rhombus(value) as encoded in bitcode; e.g., the value of
  @tt{align 8} is @rhombus(8), but that of
  @tt{uwtable(async)} is @rhombus(2) (and that of
  @tt{uwtable(sync)} is @rhombus(1)), and @tt{memory} and
  @tt{allocsize} pack their arguments into the value as LLVM
  does (where @tt{memory} also includes a version number in
  its bits from 56).
}

@doc(
  class llvm.StringAttr(
    key :: Bytes || ReadableString,
    value :: Bytes || ReadableString = #"")
){
  A string attribute (@tt{"@italic{key}"="@italic{value}"}),
  where a @rhombus(value) of @rhombus(#"") means that it has
  only a key (@tt{"@italic{key}"}). Neither the
  @rhombus(key) nor the @rhombus(value) can contain a NUL
  byte.
}

@doc(
  class llvm.TypeAttr(kind :: llvm.AttrKind, type :: maybe(llvm.Type) = #false)
){
  An attribute with a type argument, such as
  @tt{sret(%struct.S)}; a @rhombus(type) of @rhombus(#false)
  represents a type attribute without a type, which bitcode
  can also record.
}

@doc(
  class llvm.RangeAttr(
    kind :: llvm.AttrKind,
    bits :: Int.in(1, 8388608),
    lower :: Nat,
    upper :: Nat,
  )
  property (attr :: llvm.RangeAttr).signed_lower :: Int
  property (attr :: llvm.RangeAttr).signed_upper :: Int
){
  An attribute with a range of @rhombus(bits)-bit integers
  as its argument (as in @tt{range(i8 1, 10)}), which runs
  from @rhombus(lower) (inclusive) to @rhombus(upper)
  (exclusive), wrapping around. The constructor accepts any
  integers as bounds and keeps them modulo
  2@superscript{@rhombus(bits)}; the
  @rhombus(llvm.RangeAttr.signed_lower) and
  @rhombus(llvm.RangeAttr.signed_upper) properties report
  them as signed numbers.
}

@doc(
  class llvm.RangeListAttr(
    kind :: llvm.AttrKind,
    bits :: Int.in(1, 8388608),
    ranges :: List.of(Pair.of(Nat, Nat)),
  )
){
  An attribute with a list of ranges as its argument (as in
  @tt{initializes((0, 4), (8, 12))}), each a pair of a lower
  and an upper bound as for
  @rhombus(llvm.RangeAttr, ~class), which the constructor
  keeps in the same way. The @rhombus(ranges) cannot be
  empty.
}

@doc(
  enum llvm.AttrKind
  | ~is_a PosInt
  | align
  | alwaysinline
  | byval
  | inlinehint
  | inreg
  | minsize
  | naked
  | nest
  | noalias
  | nobuiltin
  | nocapture
  | noduplicate
  | noimplicitfloat
  | noinline
  | nonlazybind
  | noredzone
  | noreturn
  | nounwind
  | optsize
  | readnone
  | readonly
  | returned
  | returns_twice
  | signext
  | alignstack
  | ssp
  | sspreq
  | sspstrong
  | sret
  | sanitize_address
  | sanitize_thread
  | sanitize_memory
  | uwtable
  | zeroext
  | builtin
  | cold
  | optnone
  | inalloca
  | nonnull
  | jumptable
  | dereferenceable
  | dereferenceable_or_null
  | convergent
  | safestack
  | argmemonly
  | swiftself
  | swifterror
  | norecurse
  | inaccessiblememonly
  | inaccessiblemem_or_argmemonly
  | allocsize
  | writeonly
  | speculatable
  | strictfp
  | sanitize_hwaddress
  | nocf_check
  | optforfuzzing
  | shadowcallstack
  | speculative_load_hardening
  | immarg
  | willreturn
  | nofree
  | nosync
  | sanitize_memtag
  | preallocated
  | nomerge
  | null_pointer_is_valid
  | noundef
  | byref
  | mustprogress
  | nocallback
  | hot
  | noprofile
  | vscale_range
  | swiftasync
  | nosanitize_coverage
  | elementtype
  | disable_sanitizer_instrumentation
  | nosanitize_bounds
  | allocalign
  | allocptr
  | allockind
  | presplitcoroutine
  | fn_ret_thunk_extern
  | skipprofile
  | memory
  | nofpclass
  | optdebug
  | writable
  | coro_only_destroy_when_complete
  | dead_on_unwind
  | range
  | sanitize_numerical_stability
  | initializes
  | hybrid_patchable
  | sanitize_realtime
  | sanitize_realtime_blocking
  | coro_elide_safe
  | noext
  | nodivergencesource
  | sanitize_type
  | captures
  | dead_on_return
  | sanitize_alloc_token
  | nocreateundeforpoison
  | denormal_fpenv
  | nooutline
  | flatten
  | noipa
){
  The kind of an attribute, where each enumerated symbol is
  the attribute's name in textual IR; other kinds are
  represented by their numbers in bitcode. The kinds include
  some that LLVM 23 no longer has, but still reads:
  @rhombus(#'nocapture) (now @tt{captures(none)}), and
  @rhombus(#'argmemonly), @rhombus(#'inaccessiblememonly),
  and @rhombus(#'inaccessiblemem_or_argmemonly) (now forms
  of @tt{memory}).
}

@//=============================================================================
@section(~tag: "llvm-normalization"){What Decoding Preserves}

Decoding a module and writing it again, as bitcode or as
text, preserves what the methods of the visitors express,
but @italic{not} the file's layout, nor distinctions that
LLVM does not make either. In particular:
@itemlist(
  @item{The zero of an integer, floating-point, or byte type
  is written in the same way as a null pointer or a
  @tt{zeroinitializer}; decoding visits it with
  @rhombus(llvm.ModuleVisitor.int),
  @rhombus(llvm.ModuleVisitor.float), or
  @rhombus(llvm.ModuleVisitor.byte), and with
  @rhombus(llvm.ModuleVisitor.null) only for other types. An
  empty aggregate is a @tt{zeroinitializer}, too.},

  @item{LLVM writes arrays and fixed-length vectors whose
  elements are all numbers of the types that
  @rhombus(llvm.ModuleVisitor.data) allows (including splats
  of integers and floating-point numbers, such as @tt{splat
  (i32 1)}) as data, except that it writes arrays of @tt{i8}
  as strings; decoding visits each as it is written.},

  @item{LLVM considers every @tt{inbounds} GEP to also be
  @tt{nusw}, so decoding drops @rhombus(#'nusw) from flags
  that include @rhombus(#'inbounds).},

  @item{The fast-math flag that older versions of LLVM wrote
  for ``unsafe algebra'' decodes as all seven of the current
  flags.},

  @item{Older versions of LLVM wrote the @tt{inrange} of a
  GEP constant expression as the index of an operand, rather
  than as a range of offsets; LLVM's reader drops such an
  @tt{inrange}, and so does decoding.},

  @item{LLVM considers a global value with local linkage
  (i.e., @rhombus(#'internal) or @rhombus(#'private)), or
  with a visibility other than @rhombus(#'default) and a
  linkage other than @rhombus(#'extern_weak), to be
  @tt{dso_local}, whether or not the file says so; decoding
  gives such a value a @rhombus(~dso_local) argument of
  @rhombus(#true). LLVM also ignores the visibility and DLL
  storage class of a value with local linkage, so decoding
  gives @rhombus(#'default) for them.},

  @item{When a file omits the address space of a function or
  of the result of an @tt{alloca} (as older versions of LLVM
  did), decoding takes it from the module's data layout
  (@tt{P@italic{n}} or @tt{A@italic{n}}, respectively).},

  @item{A mask element of a @tt{shufflevector} that is
  @tt{undef} decodes as @rhombus(#false) (i.e.,
  @tt{poison}).},

  @item{A calling convention, attribute kind, or DWARF
  constant that has a name decodes as a symbol, rather than
  as its number.},

  @item{An identified struct without a name (such as @tt{%0
  = type { i32 }}) decodes as a literal struct.},

  @item{Decoding visits a @tech{specialized node} in the
  current form whatever the layout of its record, including
  the older layouts that LLVM fills in with defaults. Like
  LLVM's reader, decoding also makes a subprogram distinct
  when it is a definition, and moves bit 21 of a
  subprogram's DIFlags (the old @tt{main_subprogram} flag)
  into its DISPFlags.},

  @item{LLVM keeps the pointer-authentication data of a
  derived type in place of its alignment, and decoding a
  record that has both fails with an error; otherwise, as
  LLVM reads them, the data of a type whose tag is not
  @rhombus(#'LLVM_ptrauth_type) decodes as its alignment,
  and the alignment of a type with that tag decodes as its
  data.},

  @item{LLVM keeps only 16 bits of the column of a debug
  location, and makes a larger column 0 (i.e., unknown) as
  it reads one; decoding does the same.},

  @item{The order of a global value's metadata attachments
  of different kinds is not preserved, nor is that of
  metadata nodes.})

Decoding skips two things that LLVM can write: the order of
the uses of each value (from which @tt{llvm-dis} derives the
order of each block's ``@tt{preds}'' comment), and module
summaries (as for ThinLTO). Similarly, it skips the producer
string, the file's symbol tables and abbreviations, and
constants, metadata kinds, and operand bundle tags that
nothing uses.

@//=============================================================================
@section(~tag: "llvm-unsupported"){Unsupported Features}

The following are not currently supported; decoding a file
that uses any of them fails with an error whose message
includes ``unsupported'', unless noted otherwise:
@itemlist(
  @item{The layouts of debug-information records that
  versions of LLVM before 8 wrote and that LLVM's reader
  upgrades by rewriting them (rather than only by filling in
  defaults), all of which predate opaque pointers;
  similarly, a field of such a record that LLVM's reader
  ignores in some layout but that is not 0, bit 21 of the
  DIFlags of a node other than a subprogram (see
  @rhombus(llvm.DIFlag, ~annot)), and a
  @tt{DIGlobalVariableExpression} without an expression.},

  @item{The constant expressions that LLVM 23 no longer has
  (although older versions wrote them): @tt{select},
  @tt{icmp}, @tt{fcmp}, and @tt{fneg}, the binary operations
  and casts that @rhombus(llvm.ModuleVisitor.const_binary)
  and @rhombus(llvm.ModuleVisitor.const_cast) do not have,
  and GEPs whose source type is scalable.},

  @item{GEP constant expressions whose @tt{inrange} is empty
  or wraps around, which LLVM can represent (but textual IR
  cannot); see @rhombus(llvm.InRange, ~class).},

  @item{A @tt{callbr} of inline assembly without label
  constraints, whose indirect destinations older versions of
  LLVM passed as @tt{blockaddress} arguments instead.},

  @item{Dependent-library records (@tt{MODULE_CODE_DEPLIB}),
  which LLVM's reader accepts but ignores, and which its
  writer has not written since long before the bitcode
  version that this library reads.},

  @item{The forms of bitcode that LLVM wrote before opaque
  pointers: typed pointers, the older forms of records (such
  as calls and loads without explicit types), bitcode
  versions other than 2, linkages that imply a comdat or DLL
  storage class, and old-style aliases; also, @tt{switch}
  instructions with case ranges, files with several modules,
  and files of any epoch other than 0, which LLVM 23 cannot
  read either.},

  @item{Strings that are visited as strings, rather than as
  byte strings (see @secref("llvm-names")), but that are not
  valid UTF-8; their invalid bytes are replaced by
  @rhombus(Char"�") when decoding, without an error.})
