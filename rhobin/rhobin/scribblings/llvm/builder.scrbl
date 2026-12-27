#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/attribute open
      rhobin/llvm/builder open
      rhobin/llvm/data_layout open
      rhobin/llvm/decode open
      rhobin/llvm/function_visitor open
      rhobin/llvm/global open
      rhobin/llvm/handle open
      rhobin/llvm/module_visitor open
      rhobin/llvm/text open
      rhobin/llvm/type open
      rhombus open:
        except: Block)

@(def llvm_eval = make_rhombus_eval())

@examples(
  ~eval: llvm_eval
  ~hidden:
    import rhobin/llvm open
)

@title(~tag: "llvm-builders"){Builders}

@docmodule(~open, rhobin/llvm/builder)

A @deftech{module builder} and a @deftech{function builder}
are visitors that write bitcode. The methods that they
inherit from @rhombus(ModuleVisitor, ~class) and
@rhombus(FunctionVisitor, ~class) return @tech{handles} to
the things that they add to the module. This section
describes the methods and properties that only builders
have, which help with generating code.

See @secref("llvm-guide-writing"),
@secref("llvm-guide-control-flow"), and
@secref("llvm-guide-declaring") for examples.

@//=============================================================================
@section(~tag: "llvm-builder-checks"){Checks}

The builders check their arguments as far as the bitcode
format and LLVM's reader require. For instance, a method
fails with an error if an operand does not have the type
that the instruction implies, a name is already in use, a
flag is not allowed on the operation, or a type is one that
LLVM does not allow there. A call that fails adds nothing.

A module that is written successfully may still be invalid
IR in other respects, which LLVM's verifier (e.g., @tt{opt
-passes=verify}) reports, such as a phi that is not at the
start of its block, or a use that is not dominated by its
definition.

@//=============================================================================
@section(~tag: "llvm-module-builders"){Module Builders}

@doc(
  class ModuleBuilder():
    extends ModuleVisitor
    constructor (out :: Port.Output)
){
  A @tech{module builder}, whose
  @rhombus(ModuleVisitor.finish) method writes the module to
  @rhombus(out) as a bitcode file and flushes it. Nothing is
  written before then, since a bitcode file starts with
  things (such as its table of types) that depend on
  everything else.

  Finishing fails with an error if
  @itemlist(
    @item{an alias has no aliasee, or an ifunc has no
    resolver;},

    @item{a @tech{forward reference} is not resolved;},

    @item{a function's body is incomplete, as described for
    @rhombus(FunctionBuilder, ~class); or},

    @item{the module has already been finished.})
}

@doc(
  property (mb :: ModuleBuilder).source_filename
    :: maybe(Bytes)
){
  The name of the module's source file, or @rhombus(#false)
  if @rhombus(ModuleVisitor.set_source_filename) has not set
  it. An unset name is written as an empty one.

  That method fails with an error if the name is already
  set, even to an equal or empty one. This also applies to
  @rhombus(decode), which sets the name if the module that
  it reads has one that is not empty.
}

@doc(
  property (mb :: ModuleBuilder).triple :: maybe(String)
){
  The module's target triple, or @rhombus(#false) if
  @rhombus(ModuleVisitor.set_triple) has not set it. It can
  be set only once, like
  @rhombus(ModuleBuilder.source_filename).
}

@doc(
  property (mb :: ModuleBuilder).datalayout
    :: maybe(DataLayout)
){
  The module's data layout, or @rhombus(#false) if
  @rhombus(ModuleVisitor.set_datalayout) has not set it. It
  can be set only once, like
  @rhombus(ModuleBuilder.source_filename).

  LLVM treats a module without a data layout as having its
  default one, @rhombus(DataLayout()).

  Code that has only a function builder can use this for the
  sizes and alignments of types, by way of the
  @rhombus(module, ~datum) property:

  @examples(
    ~eval: llvm_eval
    ~defn:
      fun alloc_size(fb :: FunctionBuilder, type :: Type):
        fb.module.datalayout!!.alloc_size(type)
    ~repl:
      def mb = ModuleBuilder(Port.Output.open_bytes())
      mb.datalayout
      mb.set_datalayout(DataLayout("e-i64:64"))
      def f = mb.function("f", Type.Function(#'void, []))
      alloc_size(mb.define(f), Type.Struct([i8, i64]))
  )
}

@doc(
  method (mb :: ModuleBuilder).named_global(
    name :: Bytes || ReadableString
  ) :: maybe(Value)
){
  Returns the global value that has the given
  @rhombus(name), or @rhombus(#false) if the module has
  none.
}

@doc(
  method (mb :: ModuleBuilder).declare_function(
    name :: Bytes || ReadableString,
    type :: Type.Function,
    ~cc: cc :: CallingConv = #'ccc,
    ~attributes: attributes :: AttributeList = AttributeList(),
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~linkage: linkage = #'unspecified,
    ~visibility: visibility = #'unspecified,
    ~dll_storage: dll_storage = #'unspecified,
    ~alignment: alignment = #'unspecified,
    ~preferred_alignment: preferred_alignment = #'unspecified,
    ~section: section = #'unspecified,
    ~gc: gc = #'unspecified,
    ~unnamed_addr: unnamed_addr = #'unspecified,
    ~comdat: comdat = #'unspecified,
    ~dso_local: dso_local = #'unspecified,
    ~partition: partition = #'unspecified
  ) :: Value
){
  Returns the function that has the given @rhombus(name),
  and first declares it if the module has no global value of
  that name. A compiler can use this wherever it refers to a
  function, instead of declaring all functions in advance.
  See @secref("llvm-guide-declaring") for an example.

  The arguments are the same as for
  @rhombus(ModuleVisitor.function), except that some can
  also be @rhombus(#'unspecified), which stands for that
  method's default in a new declaration.

  If there already is a global value of that name, whether
  declared or defined, then the arguments are what the
  caller expects of it, and it is an error if it differs:
  @itemlist(
    @item{The @rhombus(type), @rhombus(cc), and
    @rhombus(addrspace) must be equal.},

    @item{The @rhombus(attributes) must all be among those
    of the global value, which can have more. However,
    attributes of a parameter or result that affect how it
    is passed must be the same on both sides. These are
    @tt{signext}, @tt{zeroext}, @tt{noext}, @tt{inreg},
    @tt{byval}, @tt{byref}, @tt{sret}, @tt{inalloca},
    @tt{preallocated}, @tt{alignstack}, @tt{nest},
    @tt{swiftself}, @tt{swifterror}, and @tt{swiftasync},
    and also @tt{align} together with @tt{byval} or
    @tt{byref}.},

    @item{Any other argument must be equal, unless it is
    @rhombus(#'unspecified).})

  The global value can be an alias or ifunc of the
  @rhombus(type), but then no argument can specify something
  that those do not have (such as attributes, a section, or
  a @rhombus(cc) other than @rhombus(#'ccc)). It is an error
  if it is a global variable.
}

@doc(
  method (mb :: ModuleBuilder).fresh_name(
    base :: Bytes || ReadableString
  ) :: Bytes
){
  Returns a name that no global value of the module has, and
  reserves it for a value that is added later. The result is
  the @rhombus(base) if that is free, and otherwise the
  @rhombus(base) followed by a period and a number (e.g.,
  @rhombus(#"str.1") for @rhombus("str")), as in LLVM.

  A module builder makes the names of global values unique
  only on request, since they are significant beyond the
  module (to a linker, for instance). Adding a value under a
  name that is taken is an error.
}

@doc(
  method (mb :: ModuleBuilder).global_string(
    bstr :: Bytes || ReadableString,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~nul_terminated: nul_terminated :: Boolean = #true,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0
  ) :: Value
){
  Adds a global variable that holds the bytes of
  @rhombus(bstr), followed by a 0 byte if
  @rhombus(nul_terminated), and returns it. Like the strings
  that LLVM's @tt{IRBuilder::CreateGlobalString} makes, the
  variable is private, constant, and @tt{unnamed_addr}, with
  an alignment of 1.

  @itemlist(
    @item{Without a @rhombus(name), the variable is unnamed,
    and is shared by every call with the same contents and
    address space.},

    @item{With a @rhombus(name), the variable is not shared,
    and @rhombus(ModuleBuilder.fresh_name) makes its name
    from the given one. All of a module's strings can thus
    be named after @rhombus(".str"), as by clang.})
}

@//=============================================================================
@section(~tag: "llvm-function-builders"){Function Builders}

@doc(
  class FunctionBuilder():
    extends FunctionVisitor
    constructor ~none
){
  A @tech{function builder}, which the
  @rhombus(ModuleVisitor.define) method of a
  @rhombus(ModuleBuilder, ~class) returns for the body of a
  function. It starts with no blocks and no insertion point.

  Its @rhombus(module, ~datum) property (see
  @rhombus(FunctionVisitor, ~class)) is that
  @rhombus(ModuleBuilder, ~class), so methods such as
  @rhombus(ModuleBuilder.declare_function) are available
  through it.

  Names of parameters, blocks, and results of instructions
  are made unique within the function, as in LLVM: one that
  is taken gets a number appended (e.g., @rhombus(#"x1") for
  @rhombus("x")).

  The body is complete if
  @itemlist(
    @item{there is at least one block;},

    @item{every block ends with a @tech{terminator};},

    @item{every @tech{forward reference} is resolved; and},

    @item{all @tech{debug records} precede an instruction.})

  @rhombus(FunctionVisitor.finish) fails with an error if it
  is not. Calling that method is optional, since the module
  builder's @rhombus(ModuleVisitor.finish) checks the same.
}

@doc(
  property (fb :: FunctionBuilder).function :: Value
  property (fb :: FunctionBuilder).params :: List.of(Value)
){
  The function whose body this is, and its parameters.
}

@doc(
  property (fb :: FunctionBuilder).entry_block
    :: maybe(Block)
){
  The function's entry block, or @rhombus(#false) if the
  function has no blocks yet. This is the first block in the
  order in which blocks are listed, so it changes if
  @rhombus(FunctionBuilder.move_block_to_end) moves that
  block.

  Code that has only a function builder can use this to add
  an alloca to the entry block, for instance, while it
  generates another block. The following function does so,
  and then moves the insertion point back to the end of its
  block. It must therefore be called with the insertion
  point at the end of a block, and not in the middle of one.

  @examples(
    ~eval: llvm_eval
    ~defn:
      fun entry_alloca(fb :: FunctionBuilder, type :: Type) :: Value:
        def block = fb.insertion_block!!
        fb.position_at_start(fb.entry_block!!)
        def slot = fb.alloca(type)
        fb.position_at_end(block)
        slot
      fun define_f(mb :: ModuleBuilder):
        def f = mb.function("f", Type.Function(#'void, []))
        def fb = mb.define(f)
        def entry = fb.block("entry")
        def exit = fb.block("exit")
        fb.position_at_end(entry)
        fb.br(exit)
        fb.position_at_end(exit)
        fb.store(mb.int(i32, 1), entry_alloca(fb, i32))
        fb.ret_void()
        #void
    ~repl:
      def out = Port.Output.open_bytes()
      def mb = ModuleBuilder(out)
      define_f(mb)
      mb.finish()
      decode(out.get_bytes(), TextPrinter(Port.Output.current()))
  )
}

@doc(
  method (fb :: FunctionBuilder).position_at_start(
    block :: Block
  ) :: Void
){
  Sets the insertion point to the start of the
  @rhombus(block), as
  @rhombus(FunctionVisitor.position_at_end) does to its end.

  Instructions inserted there come before those that the
  block already had, but stay in the order in which they are
  inserted. This suits the allocas of an entry block, for
  instance, which a compiler may generate after the entry
  block is otherwise complete. See
  @rhombus(FunctionBuilder.entry_block) for an example.
}

@doc(
  property (fb :: FunctionBuilder).insertion_block
    :: maybe(Block)
){
  The block of the insertion point, or @rhombus(#false) if
  there is none.
}

@doc(
  method (fb :: FunctionBuilder).is_terminated(
    block :: maybe(Block) = #false
  ) :: Boolean
){
  Reports whether the @rhombus(block), or else the insertion
  block, ends with a @tech{terminator}. A compiler can use
  this to avoid adding a branch after a return, for
  instance.
}

@doc(
  method (fb :: FunctionBuilder).move_block_to_end(
    block :: Block
  ) :: Void
){
  Moves a block after all others in the order in which
  blocks are listed, where the first is the entry block.

  This is useful for a block that is added early, but
  belongs after the blocks that are generated in the
  meantime, such as the block that a loop exits to, which
  the loop's branches refer to.
}

@doc(
  method (fb :: FunctionBuilder).add_incoming(
    phi :: Value,
    value :: Value,
    block :: Block
  ) :: Void
){
  Adds an incoming @rhombus(value) from the @rhombus(block)
  to the end of the @rhombus(phi), which must be the result
  of @rhombus(FunctionVisitor.phi).

  This permits a phi to be inserted before the values that
  flow into it exist, as for a loop's induction variable,
  without a @tech{forward reference}.
}
