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
@hyperlink("https://llvm.org/docs/BitCodeFormat.html"){LLVM
bitcode} (that is, the @filepath{.bc} files produced by
@tt{clang -emit-llvm -c} and @tt{llvm-as}), representing
each module as an immutable @rhombus(llvm.Module, ~class).

The representation is essentially the abstract syntax of
LLVM's textual IR (as @tt{llvm-dis} prints it and
@tt{llvm-as} reads it), but without the text: a module holds
lists of global variables, functions, and the like; a
function holds a list of blocks, and a block a list of
instructions, whose operands refer to other values by name.
The library can also print a module (or any part of one)
as textual IR (see @secref("llvm-text")), but it cannot
parse textual IR; it reads only bitcode, in the format that
LLVM 23 reads and writes. Moreover, only opaque pointers are
supported (i.e., the single @tt{ptr} type of each address
space), so bitcode that uses typed pointers (as LLVM wrote
by default before version 15) cannot be decoded.

Encoding checks a module only as far as the bitcode format
(and LLVM's reader) requires; that is, it checks that every
name refers to something, that operands have the types that
their instructions imply, and the like. A module that
encodes successfully may therefore still be invalid IR in
other respects (such as an @rhombus(llvm.Phi, ~class) that
is not at the start of its block, or a use that is not
dominated by its definition), which LLVM's verifier (e.g.,
@tt{opt -passes=verify}) reports.

A module can be constructed directly, as one expression of
immutable values, or a piece at a time with a @tech{module
builder} and @tech{function builders} (see
@secref("llvm-builders")), which suit a compiler that
generates code as it goes.

@local_table_of_contents()

@//=============================================================================
@section(~tag: "llvm-model"){Representation}

@//=============================================================================
@subsection(~tag: "llvm-names"){Names}

Within a module, global values (global variables, functions,
aliases, and ifuncs) are referred to by name, as are
identified structs, comdats, sections, and garbage
collectors; within a function, parameters, blocks, and the
results of instructions (the function's @deftech{locals})
are also referred to by name. A name that is a byte string
corresponds to a named value in textual IR (such as
@tt{@"@"main} or @tt{%sum}), and a name that is a natural
number corresponds to an unnamed one (such as @tt{@"@"0} or
@tt{%1}). A number serves only to refer to an unnamed value
within the model, and bitcode does not record it; encoding
therefore writes no names for such values, and decoding
assigns them numbers in the same way as @tt{llvm-dis}. More
specifically, unnamed global variables, aliases, ifuncs, and
functions (in that order) share one counter; within a
function, unnamed parameters, blocks, and instructions with
results (each block followed by its instructions) share
another; and unnamed identified structs are numbered in the
order in which @tt{llvm-dis} first encounters them. A module
whose numbers were chosen some other way is renumbered by
decoding.

Global values share one namespace, and the locals of each
function share another; the names of identified structs,
comdats, and named metadata each have their own. Within each
namespace, names must be distinct; moreover, since bitcode
represents an unnamed value (or struct) by the empty name,
the name of a global value, identified struct, or local
cannot be @rhombus(#""). LLVM also cannot read a parameter's
or an instruction's name that contains a NUL character.
Encoding fails with an error for such names. In contrast,
the name of a comdat or of named metadata can be empty,
since bitcode has no unnamed comdats or named metadata; LLVM
reads, verifies, and writes such names (although only the
comdat's, as @tt{$""}, has a form in textual IR), and so
does this library.

Names are byte strings rather than strings, since LLVM gives
them no particular encoding (in particular, it does not
require them to be UTF-8), and so are the names of sections,
partitions, and named metadata, the strings of metadata
(including those of @tech{specialized nodes}), the keys and
values of string attributes, the tags of operand bundles,
inline assembly, and a module's source file name; each is
therefore always an
@rhombus(ImmutableBytes, ~annot), which decoding reproduces
exactly. For convenience, however, a field written below as
@rhombus(Bytes || ReadableString, ~annot) also accepts a
mutable byte string (which is copied) or a string (which is
encoded as UTF-8), and converts it to an
@rhombus(ImmutableBytes, ~annot); so do the annotations that
include a name or a metadata string, such as
@rhombus(llvm.GlobalName, ~annot) and
@rhombus(llvm.MDElement, ~annot). The other strings of the
model, which name things that LLVM or a target defines (such
as metadata kinds, synchronization scopes, and target CPUs),
are strings.

@//=============================================================================
@subsection(~tag: "llvm-operands"){Operands and Types}

An operand of an instruction is an
@rhombus(llvm.Value, ~annot): an
@rhombus(llvm.LocalRef, ~class), which refers to a parameter
or to the result of an instruction by name; a
@tech{constant}, which includes an
@rhombus(llvm.GlobalRef, ~class) to a global value; or an
@rhombus(llvm.MetadataValue, ~class), which wraps metadata
as an argument of a call. Operands do not carry types.
Instead, the type of a local follows from its definition (a
parameter's from its function's type, and an instruction's
result from the instruction and the types of its operands),
and the type of a constant from the constant itself; in
particular, a reference to a global value has the type
@tt{ptr} in that value's address space. Accordingly, the
instructions whose result types do not follow from their
operands (such as @rhombus(llvm.Load, ~class),
@rhombus(llvm.Alloca, ~class), @rhombus(llvm.Phi, ~class),
and @rhombus(llvm.Cast, ~class)) hold the types that textual
IR spells out for them, and other instructions do not.
Encoding infers the types of all results in the same way as
LLVM.

Types are plain data, which compare with @rhombus(==), with
the exception of identified structs, which are referred to
by name (see @rhombus(llvm.NamedType, ~class)) and defined
in @rhombus(llvm.Module.structs).

@//=============================================================================
@subsection(~tag: "llvm-metadata-model"){Metadata}

The metadata nodes of a module are all kept in
@rhombus(llvm.Module.metadata), and everything else refers
to a node by its @deftech{metadata index}, which is its
index in that list; that includes the elements of other
nodes, @rhombus(llvm.NamedMetadata, ~class), the metadata
attachments of instructions, global variables, functions,
and ifuncs, @rhombus(llvm.MetadataValue, ~class), and the
debug locations and debug records of instructions.

Attachments are recorded in a map from the attachment's kind
(such as @rhombus("tbaa"), without the @tt{!} of textual IR).
An instruction has at most one attachment of each kind, and
its map gives the metadata index of the attached node. A
global variable, function, or ifunc can have several of the
same kind (such as the @tt{!type} attachments of a vtable,
one for each type that it is compatible with), and its map
therefore gives a non-empty list of metadata indices, whose
order is preserved. The order of attachments of different
kinds is not.

LLVM's bitcode writer moves the nodes that only one function
uses into that function's own metadata block. Decoding
collects the nodes of the module's block followed by those
of each function's block (in the order of the functions)
into @rhombus(llvm.Module.metadata), and encoding writes
every node into the module's block, in order; decoding an
encoded module therefore produces the same list of nodes.
A function's block also holds its @tech{function-local
metadata}, which is not a node, but is represented where it
is used (see @secref("llvm-debug")); encoding writes it into
that function's block, as LLVM does.

Besides generic metadata (i.e., tuples, strings, and
constants), a module's nodes can be the @tech{specialized
nodes} of debug information, which
@secref("llvm-debug-info") describes.

@//=============================================================================
@subsection(~tag: "llvm-normalization"){Normalization}

Decoding and then re-encoding a module preserves everything
this library represents, but @italic{not} the file's layout.
Conversely, decoding an encoded module produces an equal
@rhombus(llvm.Module, ~class) whenever that module is in
@deftech{normal form}, as every decoded module is, and
encoding is deterministic. In normal form, a module's
unnamed values and structs are numbered as decoding numbers
them (see @secref("llvm-names")), every instruction with a
result has a name, its identified structs are listed in
@rhombus(llvm.Module.structs) in the order in which
@tt{llvm-dis} first encounters them (followed by those that
nothing uses), and moreover:
@itemlist(
  @item{An integer constant is unsigned; that is, the
  constructor of @rhombus(llvm.IntConstant, ~class) keeps
  its value modulo 2@superscript{@italic{w}} (where
  @italic{w} is the integer's width). The bounds of an
  @rhombus(llvm.RangeAttr, ~class) or
  @rhombus(llvm.RangeListAttr, ~class) are kept in the same
  way, and the constructor of
  @rhombus(llvm.AttributeList, ~class) drops trailing empty
  sets of parameter attributes.},

  @item{LLVM writes the zero of an integer, floating-point,
  or byte type (such as @tt{i32 0}) in the same way as a
  null pointer or a @tt{zeroinitializer}; decoding produces
  an @rhombus(llvm.IntConstant, ~class),
  @rhombus(llvm.FloatConstant, ~class), or
  @rhombus(llvm.ByteConstant, ~class) for such a zero, and
  an @rhombus(llvm.NullConstant, ~class) only for other
  types. Bitcode has no empty aggregate, data, or string
  constants, so encoding writes one as a
  @tt{zeroinitializer}, which decodes as an
  @rhombus(llvm.NullConstant, ~class).},

  @item{LLVM writes arrays and fixed-length vectors whose
  elements are all integers, bytes, or floating-point
  numbers of the types @tt{i8}, @tt{i16}, @tt{i32},
  @tt{i64}, @tt{b8}, @tt{b16}, @tt{b32}, @tt{b64},
  @tt{half}, @tt{bfloat}, @tt{float}, or @tt{double}
  (including splats, such as @tt{splat (i32 1)}) as data,
  which decodes as an @rhombus(llvm.DataConstant, ~class),
  except that it writes arrays of @tt{i8} as strings, which
  decode as an @rhombus(llvm.StringConstant, ~class), and
  arrays of @tt{b8} as strings, too, which decode as an
  @rhombus(llvm.DataConstant, ~class) all the same (since
  the model has no strings of bytes). A splat of a byte
  (such as @tt{splat (b32 7)}), however, decodes as an
  @rhombus(llvm.ByteConstant, ~class) of the vector type.},

  @item{LLVM considers every @tt{inbounds} GEP to also be
  @tt{nusw}, so encoding adds @rhombus(#'nusw) to the flags
  of a GEP whose flags include @rhombus(#'inbounds), and
  decoding drops it.},

  @item{The fast-math flag that older versions of LLVM wrote
  for ``unsafe algebra'' decodes as all seven of the current
  flags.},

  @item{Older versions of LLVM wrote the @tt{inrange} of a
  GEP constant expression as the index of an operand, rather
  than as a range of offsets; LLVM's reader drops such an
  @tt{inrange}, and so does decoding. Similarly, they wrote
  @tt{ptrauth} constants without a deactivation symbol, which
  decodes as a null pointer (of the address discriminator's
  type).},

  @item{LLVM considers a global value with local linkage
  (i.e., @rhombus(#'internal) or @rhombus(#'private)), or
  with a visibility other than @rhombus(#'default) and a
  linkage other than @rhombus(#'extern_weak), to be
  @tt{dso_local}, whether or not the file says so; decoding
  sets the @tt{dso_local} field of such a value to
  @rhombus(#true). LLVM also ignores the visibility and DLL
  storage class of a value with local linkage, so decoding
  sets them to @rhombus(#'default), and encoding rejects
  others.},

  @item{Each fragment of the module's inline assembly
  (@rhombus(llvm.Module.asm)) is non-empty and ends with a
  newline, and its properties differ from those of the
  fragment before it. Like LLVM's reader, decoding adds a
  newline to each piece of a module's assembly that lacks
  it, joins consecutive pieces with the same properties into
  one fragment, and drops empty pieces; encoding writes each
  fragment as it is.},

  @item{When a file omits the address space of a function or
  of the result of an @rhombus(llvm.Alloca, ~class) (as
  older versions of LLVM did), decoding takes it from the
  module's data layout (@tt{P@italic{n}} or
  @tt{A@italic{n}}, respectively); encoding always writes
  it.},

  @item{LLVM has no single constant for a splat of a nonzero
  integer whose type is a scalable vector, so @tt{splat
  (i32 1)} of such a type decodes as the constant expression
  that LLVM writes for it: a
  @rhombus(llvm.ShuffleVectorConstant, ~class) of an
  @rhombus(llvm.InsertElementConstant, ~class). An
  @rhombus(llvm.IntConstant, ~class) of a scalable vector
  type is also in normal form, but LLVM turns it into that
  expression if it reads the module and writes it again.},

  @item{A mask element of an
  @rhombus(llvm.ShuffleVector, ~class) or
  @rhombus(llvm.ShuffleVectorConstant, ~class) that is
  @tt{undef} decodes as @rhombus(#false) (i.e.,
  @tt{poison}).},

  @item{A calling convention or attribute kind that has a
  name is a symbol, rather than its number; decoding
  produces @rhombus(#'fastcc), for instance, where
  @rhombus(8) would encode the same convention.},

  @item{The strings of @tech{specialized nodes} (other than
  the source of an @rhombus(llvm.DIFile, ~class)) are
  @tech{canonical}; decoding gives @rhombus(#"") for
  either an empty string or null, and encoding writes
  @rhombus(#"") as null.},

  @item{Decoding gives a specialized node in the current
  form whatever the layout of its record, including the
  older layouts that LLVM fills in with defaults; in
  particular, a size or offset that a record holds as a
  number, rather than as metadata, decodes as an
  @rhombus(llvm.IntConstant, ~class) of type @tt{i64}. Like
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

  @item{Synchronization scopes (as in
  @rhombus(llvm.Load.syncscope)) and metadata kinds are
  strings, which bitcode stores in tables; their numbering
  within a file is not preserved.},

  @item{LLVM keeps only 16 bits of the column of a debug
  location, and makes a larger column 0 (i.e., unknown) as
  it reads one; decoding does the same, and
  @rhombus(llvm.DebugLoc, ~class) accepts only 16-bit
  columns.})

Decoding skips, and encoding does not write, two things that
LLVM can write: the order of the uses of each value (from
which @tt{llvm-dis} derives the order of each block's
``@tt{preds}'' comment), and module summaries (as for
ThinLTO); neither is therefore preserved. Similarly, the
producer string, the file's symbol tables and abbreviations,
and any unused metadata kinds and operand bundle tags are
not preserved.

@margin_note{LLVM's reader folds some constant expressions
as it reads them (such as an @tt{add} of two integer
constants, or a @tt{bitcast} to the same type), and this
library does not; @tt{llvm-dis} can therefore show a module
encoded by this library with simpler constants than its
@rhombus(llvm.Module, ~class) has.}

@//=============================================================================
@subsection(~tag: "llvm-unsupported"){Unsupported Features}

The following are not currently supported; decoding a file
that uses any of them fails with an error whose message
begins with ``unsupported'', unless noted otherwise:
@itemlist(
  @item{Reading the textual format (@filepath{.ll} files),
  which modules can only be printed in (see
  @secref("llvm-text")).},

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
  and casts that the constructors of
  @rhombus(llvm.BinaryConstant, ~class) and
  @rhombus(llvm.CastConstant, ~class) reject, and GEPs whose
  source type is scalable.},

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

  @item{Strings that the model keeps as strings, rather than
  byte strings (see @secref("llvm-names")), that are not
  valid UTF-8; their invalid bytes are replaced by
  @rhombus(Char"�") when decoding, without an error.})

@//=============================================================================
@section(~tag: "llvm-module"){Modules and Global Values}

@doc(
  class llvm.Module(
    ~source_filename: source_filename :: Bytes || ReadableString = #"",
    ~triple: triple :: String = "",
    ~datalayout: datalayout :: String = "",
    ~asm: asm :: List.of(llvm.AsmFragment) = [],
    ~structs: structs :: List.of(llvm.NamedStruct) = [],
    ~comdats: comdats :: List.of(llvm.Comdat) = [],
    ~globals: globals :: List.of(llvm.GlobalVariable) = [],
    ~functions: functions :: List.of(llvm.Function) = [],
    ~aliases: aliases :: List.of(llvm.Alias) = [],
    ~ifuncs: ifuncs :: List.of(llvm.IFunc) = [],
    ~metadata: metadata :: List.of(llvm.AnyMDNode) = [],
    ~named_metadata: named_metadata :: List.of(llvm.NamedMetadata) = [])
){
  Represents an LLVM module.

  The @rhombus(source_filename), @rhombus(triple), and
  @rhombus(datalayout) are the module's source file name,
  target triple, and data layout, respectively, where an
  empty one means that the module has none. The
  @rhombus(asm) is the module's inline assembly, in
  fragments (see @rhombus(llvm.AsmFragment, ~class)). The
  @rhombus(structs) define the module's identified structs,
  and the @rhombus(metadata) holds all of its metadata
  nodes, which are referred to by their
  @tech(~key: "metadata index"){metadata indices}; the other
  fields hold what their names suggest.

  Cross-references within a module (by name or by metadata
  index) are not checked when a module is constructed, but
  only once it is encoded.

  @examples(
    ~eval: llvm_eval
    ~defn:
      def mod:
        llvm.Module(
          ~triple: "aarch64-unknown-linux-gnu",
          ~globals: [
            llvm.GlobalVariable(
              "greeting",
              llvm.ArrayType(6, llvm.i8),
              ~initializer: llvm.StringConstant(#"hello\0"),
              ~constant: #true,
              ~linkage: #'private,
              ~unnamed_addr: #'global,
              ~alignment: 1,
              // implied by private linkage
              ~dso_local: #true)],
          ~functions: [
            llvm.Function(
              "add",
              llvm.FunctionType(llvm.i32, [llvm.i32, llvm.i32]),
              ~param_names: ["a", "b"],
              ~blocks: [
                llvm.Block(
                  "entry",
                  [
                    llvm.Binary(
                      #'add, llvm.LocalRef("a"), llvm.LocalRef("b"),
                      ~flags: {#'nsw},
                      ~name: "sum"),
                    llvm.Ret(llvm.LocalRef("sum"))])])])
    ~repl:
      def bstr = mod.to_bytes()
      bstr.length()
      llvm.Module.from_bytes(bstr) == mod
  )
}

@doc(
  fun llvm.Module.read(in :: Port.Input = Port.Input.current())
    :: llvm.Module
  fun llvm.Module.from_bytes(bstr :: Bytes) :: llvm.Module
){
  Decodes a bitcode file, either reading it from
  @rhombus(in) (until an end-of-file) or taking it from
  @rhombus(bstr). The file may start with the wrapper header
  that Apple platforms use, and may end with padding, of
  zeros or (as in LLVM) of up to 8 bytes of anything.

  Decoding fails with an error if the input is not
  well-formed bitcode of a single module, including when a
  record has the wrong number of fields, holds an unknown
  code, or refers to a type, value, block, or metadata node
  by an ID that is out of range, and when two global values
  have the same name. Decoding also fails with an error if
  the module uses a feature that this library does not
  support (see @secref("llvm-unsupported")); it never drops
  anything silently, other than what
  @secref("llvm-normalization") lists as not preserved and
  the invalid UTF-8 noted in @secref("llvm-unsupported").

  @rhombusblock(
    def mod:
      Port.Input.using ~file "hello.bc":
        llvm.Module.read()
    for (fn in mod.functions):
      unless fn.is_declaration
      | println(fn.name, ": ", fn.blocks.length(), " blocks")
  )
}

@doc(
  method (mod :: llvm.Module).write(out :: Port.Output = Port.Output.current())
    :: Void
  method (mod :: llvm.Module).to_bytes() :: Bytes
){
  Encodes @rhombus(mod) as a bitcode file, either writing it
  to @rhombus(out) or returning it as a byte string.

  Encoding fails with an error if @rhombus(mod) cannot be
  written as bitcode that LLVM's reader accepts, as
  described for each class of the model; this includes the
  following cases:
  @itemlist(
    @item{a name is used twice within its namespace, or is
    empty where that is not allowed (see
    @secref("llvm-names"));},

    @item{a name refers to an undefined global value,
    identified struct, comdat, local, or block, or a
    @tech{metadata index} is out of range;},

    @item{a type is one that LLVM does not allow, such as an
    array of @rhombus(#'void), a function with a parameter
    of type @rhombus(#'label), or an identified struct that
    contains itself;},

    @item{a constant or operand does not have the type that
    its context implies (e.g., the initializer of a global
    variable, the elements of an aggregate constant, the
    second operand of an @rhombus(llvm.Binary, ~class), or
    the arguments of an @rhombus(llvm.Call, ~class)), or an
    operand that must be a pointer, integer, or
    floating-point value (or vector of them) is not;},

    @item{a block has no instructions, does not end with a
    terminator, or has a terminator other than at its end,
    or an instruction without a result has a name; or},

    @item{an attribute, ordering, or set of flags is not
    valid where it appears.})
}

@doc(
  annot.macro 'llvm.GlobalName'
  annot.macro 'llvm.LocalName'
){
  The names of global values and identified structs (and
  @tech{locals} and blocks, respectively), which are
  satisfied by any byte string or string (for a named value,
  converting a string to its UTF-8 encoding and a mutable
  byte string to an immutable one) or natural number (for an
  unnamed one), as described in @secref("llvm-names").
}

@doc(
  annot.macro 'llvm.Alignment'
){
  Satisfied by a power of two that is at most
  2@superscript{32}, the largest alignment that LLVM
  supports.
}

@doc(
  class llvm.GlobalVariable(
    name :: llvm.GlobalName,
    type :: llvm.Type,
    ~initializer: initializer :: maybe(llvm.Constant) = #false,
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
    ~metadata: metadata :: Map.of(String, Nat || NonemptyList.of(Nat)) = {},
    ~partition: partition :: Bytes || ReadableString = #"",
    ~sanitizer: sanitizer :: Set.of(llvm.SanitizerFlag) = Set{},
    ~code_model: code_model :: maybe(llvm.CodeModel) = #false,
    ~attributes: attributes :: Set.of(llvm.Attribute) = Set{})
){
  A global variable, which is defined iff it has an
  @rhombus(initializer).

  The @rhombus(type) is the type of the variable's value,
  rather than of the variable itself, which is a pointer in
  the @rhombus(addrspace); the @rhombus(type) must be a
  valid element type of an array (i.e., anything other than
  @rhombus(#'void), @rhombus(#'label), @rhombus(#'metadata),
  @rhombus(#'token), @rhombus(#'x86_amx), or an
  @rhombus(llvm.FunctionType, ~class)), and the
  @rhombus(initializer) must be of that type. A
  @rhombus(constant) variable is one whose value never
  changes. The @rhombus(section) refers to a section by
  name, and the @rhombus(comdat) to one of
  @rhombus(llvm.Module.comdats) by name. The
  @rhombus(metadata) maps each attachment kind to the
  @tech(~key: "metadata index"){metadata indices} of the
  attachments of that kind, in order; the constructor
  converts a single index to a list of it, so that the field
  always has lists. The other fields correspond directly to
  the keywords of textual IR (such as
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
    @rhombus(llvm.StringAttr("bss-section", ".bss.mine"))).
    Bitcode stores them in the same tables as the attributes
    of functions, and encoding checks them in the same
    way.})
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
  IR (see @rhombus(llvm.GlobalVariable, ~class)).
}

@doc(
  class llvm.Function(
    name :: llvm.GlobalName,
    type :: llvm.FunctionType,
    ~param_names: param_names :: List.of(llvm.LocalName) = [],
    ~blocks: blocks :: List.of(llvm.Block) = [],
    ~linkage: linkage :: llvm.Linkage = #'external,
    ~visibility: visibility :: llvm.Visibility = #'default,
    ~dll_storage: dll_storage :: llvm.DllStorage = #'default,
    ~cc: cc :: llvm.CallingConv = #'ccc,
    ~attributes: attributes :: llvm.AttributeList = llvm.AttributeList(),
    ~alignment: alignment :: maybe(llvm.Alignment) = #false,
    ~section: section :: maybe(Bytes || ReadableString) = #false,
    ~gc: gc :: maybe(String) = #false,
    ~unnamed_addr: unnamed_addr :: llvm.UnnamedAddr = #'none,
    ~comdat: comdat :: maybe(Bytes || ReadableString) = #false,
    ~personality: personality :: maybe(llvm.Constant) = #false,
    ~dso_local: dso_local :: Boolean = #false,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~metadata: metadata :: Map.of(String, Nat || NonemptyList.of(Nat)) = {},
    ~prefix: prefix :: maybe(llvm.Constant) = #false,
    ~prologue: prologue :: maybe(llvm.Constant) = #false,
    ~preferred_alignment: preferred_alignment :: maybe(llvm.Alignment) = #false,
    ~partition: partition :: Bytes || ReadableString = #"")
  property (fn :: llvm.Function).is_declaration :: Boolean
){
  A function, which is a definition if it has
  @rhombus(blocks) (the first of which is its entry block),
  and a declaration otherwise; the
  @rhombus(llvm.Function.is_declaration) property reports
  which.

  The @rhombus(param_names) name the parameters of a
  definition, and so must have exactly one name for each of
  the parameters of the @rhombus(type); a declaration has no
  parameter names, and so they must be empty. The
  constructor fails with an error otherwise.

  The @rhombus(cc) is the function's calling convention, and
  the @rhombus(attributes) are the attributes of the
  function, its result, and its parameters. The @rhombus(gc)
  names the function's garbage collector, and the
  @rhombus(personality) is its exception-handling
  personality (usually an @rhombus(llvm.GlobalRef, ~class)
  to a function). The @rhombus(section), @rhombus(comdat),
  @rhombus(partition), and @rhombus(metadata) are as for
  @rhombus(llvm.GlobalVariable, ~class), and the other
  fields correspond directly to the keywords of textual IR.

  In particular, the @rhombus(prefix) and @rhombus(prologue)
  are the function's prefix data and prologue data
  (@tt{prefix} and @tt{prologue} in textual IR): constants
  that a code generator emits immediately before the
  function's entry point and at the start of its body,
  respectively. The @rhombus(preferred_alignment)
  (@tt{prefalign}) is a hint for the function's alignment,
  in contrast to the @rhombus(alignment) (@tt{align}), which
  is a minimum; the function's final alignment is generally
  somewhere between the two.
}

@doc(
  class llvm.Block(
    name :: llvm.LocalName,
    instructions :: List.of(llvm.Instruction) = [])
){
  A basic block of a function's body. A block must have at
  least one instruction, and its last instruction must be a
  terminator (i.e., an @rhombus(llvm.Ret, ~class),
  @rhombus(llvm.Br, ~class), @rhombus(llvm.CondBr, ~class),
  @rhombus(llvm.Switch, ~class),
  @rhombus(llvm.IndirectBr, ~class),
  @rhombus(llvm.Invoke, ~class),
  @rhombus(llvm.Resume, ~class), or
  @rhombus(llvm.Unreachable, ~class)), which no other
  instruction of the block can be.
}

@doc(
  class llvm.Alias(
    name :: llvm.GlobalName,
    type :: llvm.Type,
    aliasee :: llvm.Constant,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~linkage: linkage :: llvm.Linkage = #'external,
    ~visibility: visibility :: llvm.Visibility = #'default,
    ~dll_storage: dll_storage :: llvm.DllStorage = #'default,
    ~thread_local: thread_local :: llvm.ThreadLocal = #'none,
    ~unnamed_addr: unnamed_addr :: llvm.UnnamedAddr = #'none,
    ~dso_local: dso_local :: Boolean = #false,
    ~partition: partition :: Bytes || ReadableString = #"")
){
  An alias, which is another name for the address that the
  @rhombus(aliasee) computes (usually an
  @rhombus(llvm.GlobalRef, ~class), possibly offset by an
  @rhombus(llvm.GepConstant, ~class)). The @rhombus(type) is
  the type of the value at that address, and the
  @rhombus(aliasee) must be of type @tt{ptr} in the
  @rhombus(addrspace). The @rhombus(partition) is as for
  @rhombus(llvm.GlobalVariable, ~class).
}

@doc(
  class llvm.IFunc(
    name :: llvm.GlobalName,
    type :: llvm.Type,
    resolver :: llvm.Constant,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~linkage: linkage :: llvm.Linkage = #'external,
    ~visibility: visibility :: llvm.Visibility = #'default,
    ~dso_local: dso_local :: Boolean = #false,
    ~partition: partition :: Bytes || ReadableString = #"",
    ~metadata: metadata :: Map.of(String, Nat || NonemptyList.of(Nat)) = {})
){
  An ifunc, which is a name for an address that a dynamic
  linker (or, on Mach-O, the first call) determines at run
  time by calling the @rhombus(resolver), which is usually
  an @rhombus(llvm.GlobalRef, ~class) to a function that
  returns a pointer. The @rhombus(type) is the type of the
  value at that address (usually a function type), and the
  @rhombus(resolver) must be of type @tt{ptr} in the
  @rhombus(addrspace); encoding fails with an error
  otherwise. The @rhombus(partition) and @rhombus(metadata)
  are as for @rhombus(llvm.GlobalVariable, ~class), and the
  other fields as for @rhombus(llvm.Alias, ~class).

  Bitcode records no DLL storage class, thread-local model,
  or @tt{unnamed_addr} for an ifunc, so it has none.
}

@doc(
  class llvm.AsmFragment(
    asm :: Bytes || ReadableString,
    ~target_cpu: target_cpu :: String = "",
    ~target_features: target_features :: String = "")
){
  A fragment of a module's inline assembly (the lines of a
  group of @tt{module asm} lines in textual IR, each ended
  by a newline), and the target CPU and target features for
  which to assemble it, where @rhombus("") means those of
  the module. The latter correspond to the properties of
  textual IR, as in @tt{module
  asm(target_cpu: "cortex-a57", target_features: "+crc")},
  which LLVM 23 writes as @tt{MODULE_CODE_ASM_PROPERTY}
  records; they let a module combine assembly written for
  different subtargets (e.g., when LTO links modules
  compiled with different options).

  Consecutive fragments with the same properties are joined
  by decoding, as described in
  @secref("llvm-normalization").
}

@doc(
  class llvm.Comdat(
    name :: Bytes || ReadableString,
    selection :: llvm.ComdatSelection = #'any)
  enum llvm.ComdatSelection
  | any
  | exactmatch
  | largest
  | nodeduplicate
  | samesize
){
  A comdat, which global variables and functions can belong
  to (by its @rhombus(name)), and its selection kind, which
  determines how a linker chooses among comdats of the same
  name.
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
@section(~tag: "llvm-types"){Types}

@doc(
  annot.macro 'llvm.Type'
){
  Satisfied by a type: an @rhombus(llvm.IntType, ~class),
  @rhombus(llvm.ByteType, ~class),
  @rhombus(llvm.PtrType, ~class),
  @rhombus(llvm.FunctionType, ~class),
  @rhombus(llvm.StructType, ~class),
  @rhombus(llvm.NamedType, ~class),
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
  value that is loaded or stored; it has no
  @rhombus(llvm.NullConstant, ~class) either.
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
  have constants (see @rhombus(llvm.ByteConstant, ~class)).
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
    elements :: List.of(llvm.Type) = [],
    ~packed: packed :: Boolean = #false)
){
  A literal struct type (@tt{{ ... }}, or @tt{<{ ... }>}
  when @rhombus(packed)), which is the same as any other
  with the same @rhombus(elements) and @rhombus(packed). An
  element type can be anything other than @rhombus(#'void),
  @rhombus(#'label), @rhombus(#'metadata),
  @rhombus(#'token), or a function type.
}

@doc(
  class llvm.NamedType(name :: llvm.GlobalName)
  class llvm.NamedStruct(
    name :: llvm.GlobalName,
    ~body: body :: maybe(List.of(llvm.Type)) = #false,
    ~packed: packed :: Boolean = #false)
){
  A reference to an identified struct type by its name
  (@tt{%@italic{name}} in textual IR), and the definition of
  one, as found in @rhombus(llvm.Module.structs). An
  identified struct is distinct from any other type, even if
  it has the same elements.

  The @rhombus(body) holds the struct's element types, as
  for @rhombus(llvm.StructType, ~class), or is
  @rhombus(#false) for an opaque struct, which cannot be
  @rhombus(packed). A struct can refer to itself only
  indirectly (e.g., by a pointer, which is opaque anyway);
  encoding fails with an error if a struct contains itself.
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
  @rhombus(llvm.NullConstant, ~class)) only if its name is
  @tt{aarch64.svcount}, @tt{riscv.vector.tuple},
  @tt{wasm.funcref}, @tt{wasm.externref}, or one that starts
  with @tt{spirv.} (other than @tt{spirv.Image},
  @tt{spirv.SignedImage}, @tt{spirv.Type},
  @tt{spirv.IntegralConstant}, @tt{spirv.Literal}, and
  @tt{spirv.Padding}); only @tt{llvm.test.vectorelement} can
  be an element of a vector; and only @tt{aarch64.svcount}
  and @tt{riscv.vector.tuple} are scalable, as for
  @rhombus(llvm.GepConstant, ~class). A type of any other
  name has none of these properties.

  LLVM also requires the types of some names to have
  particular numbers of parameters: @tt{aarch64.svcount} has
  none, @tt{riscv.vector.tuple} one type and one integer,
  @tt{amdgcn.named.barrier} one integer and no types, and
  @tt{amdgpu.stridemark} at most one integer and no types.
  The constructor fails with an error otherwise.

  @margin_note{Since the properties of a target extension
  type are particular to a version of LLVM, a module that
  uses a type unknown to this library may encode as
  bitcode that a newer LLVM rejects, or fail to encode
  although that LLVM would accept it.}
}

@//=============================================================================
@section(~tag: "llvm-constants"){Values and Constants}

@doc(
  interface llvm.Value
  interface llvm.Constant:
    extends llvm.Value
){
  An operand value, as described in
  @secref("llvm-operands"), and a @deftech{constant}, which
  is a value that every class in this section other than
  @rhombus(llvm.LocalRef, ~class) represents.
}

@doc(
  class llvm.LocalRef(name :: llvm.LocalName):
    implements llvm.Value
){
  A reference to a parameter or to the result of an
  instruction by its name; it cannot refer to a block (the
  address of a block, as for an
  @rhombus(llvm.IndirectBr, ~class), is a
  @rhombus(llvm.BlockAddressConstant, ~class)).
}

@doc(
  class llvm.GlobalRef(name :: llvm.GlobalName):
    implements llvm.Constant
){
  A reference to a global variable, function, alias, or
  ifunc by its name, which is a pointer in the address space
  of that global value.
}

@doc(
  class llvm.IntConstant(
    type :: llvm.IntType || llvm.VectorType,
    value :: Nat,
  ):
    implements llvm.Constant
  property (k :: llvm.IntConstant).signed_value :: Int
){
  An integer, or a vector whose elements are all that
  integer (a ``splat'') if the @rhombus(type) is a vector
  type, which must then be a vector of integers. The
  constructor accepts any integer as the @rhombus(value),
  and keeps it modulo 2@superscript{@italic{w}} (where
  @italic{w} is the width of the integer type), so that the
  @rhombus(value) is unsigned; the
  @rhombus(llvm.IntConstant.signed_value) property reports
  it as a signed number.

  @examples(
    ~eval: llvm_eval
    ~repl:
      def k = llvm.IntConstant(llvm.i8, -1)
      k.value
      k.signed_value
  )
}

@doc(
  class llvm.FloatConstant(
    type :: llvm.FloatType || llvm.VectorType,
    bits :: Nat,
  ):
    implements llvm.Constant
){
  A floating-point number, or a splat of one (as for
  @rhombus(llvm.IntConstant, ~class)), by its
  @rhombus(bits), which must fit the width of its type. The
  bits are those of the IEEE format, except for
  @rhombus(#'x86_fp80), whose 80 bits are those of the x87
  format, and @rhombus(#'ppc_fp128), whose 128 bits are
  those of a pair of doubles (as LLVM's @tt{APFloat} holds
  them).
}

@doc(
  class llvm.ByteConstant(
    type :: llvm.ByteType || llvm.VectorType,
    value :: Nat,
  ):
    implements llvm.Constant
){
  A byte whose bits are those of an integer, or a splat of
  one (as for @rhombus(llvm.IntConstant, ~class)), in which
  case the @rhombus(type) must be a vector of bytes. As for
  @rhombus(llvm.IntConstant, ~class), the constructor keeps
  the @rhombus(value) modulo 2@superscript{@italic{w}}, so
  that it is unsigned. A byte that holds a pointer (in whole
  or in part) or poison has no constant.
}

@doc(
  class llvm.NullConstant(type :: llvm.Type):
    implements llvm.Constant
  class llvm.UndefConstant(type :: llvm.Type):
    implements llvm.Constant
  class llvm.PoisonConstant(type :: llvm.Type):
    implements llvm.Constant
){
  The zero value of a type (@tt{null}, @tt{zeroinitializer},
  or @tt{none}), @tt{undef}, and @tt{poison}, respectively,
  of the given @rhombus(type).

  The @rhombus(type) of an
  @rhombus(llvm.NullConstant, ~class) must be a pointer,
  struct, array, vector, or @rhombus(#'token) type, or a
  target extension type that has a @tt{zeroinitializer} (as
  described for @rhombus(llvm.TargetExtType, ~class)), and
  the constructor fails with an error otherwise; the zero of
  an integer, floating-point, or byte type is an
  @rhombus(llvm.IntConstant, ~class),
  @rhombus(llvm.FloatConstant, ~class), or
  @rhombus(llvm.ByteConstant, ~class), as described in
  @secref("llvm-normalization").
}

@doc(
  class llvm.AggregateConstant(
    type :: llvm.StructType || llvm.NamedType || llvm.ArrayType || llvm.VectorType,
    elements :: List.of(llvm.Constant),
  ):
    implements llvm.Constant
){
  A struct, array, or vector of the @rhombus(elements), each
  of which must be of the corresponding element type of the
  @rhombus(type). The number of @rhombus(elements) must
  match the @rhombus(type), which cannot be a scalable
  vector type; the constructor fails with an error otherwise
  (except that the length of an identified struct is checked
  only by encoding).
}

@doc(
  class llvm.DataConstant(
    type :: llvm.ArrayType || llvm.VectorType,
    elements :: List.of(Nat),
  ):
    implements llvm.Constant
){
  An array or vector of integers, bytes, or floating-point
  numbers, given as unsigned integers or bits (as for
  @rhombus(llvm.IntConstant, ~class),
  @rhombus(llvm.ByteConstant, ~class), and
  @rhombus(llvm.FloatConstant, ~class)), respectively; this
  corresponds to LLVM's @tt{ConstantDataSequential}. The
  number of @rhombus(elements) must match the
  @rhombus(type), which cannot be a scalable vector type,
  and each element must fit the element type; the
  constructor fails with an error otherwise.

  Moreover, the element type must be an integer or byte type
  of 8, 16, 32, or 64 bits, or @rhombus(#'half),
  @rhombus(#'bfloat), @rhombus(#'float), or
  @rhombus(#'double); encoding fails with an error
  otherwise.
}

@doc(
  class llvm.StringConstant(bytes :: Bytes || ReadableString):
    implements llvm.Constant
){
  An array of bytes, whose type is @tt{[@italic{n} x i8]}
  (where @italic{n} is the length of @rhombus(bytes)); this
  corresponds to @tt{c"..."} in textual IR. A C string's
  terminating NUL is part of the @rhombus(bytes). (An array
  of the byte type @tt{b8} is an
  @rhombus(llvm.DataConstant, ~class), instead.)

  The @rhombus(bytes) are always an
  @rhombus(ImmutableBytes, ~annot); as for names, the
  constructor copies a mutable byte string, and encodes a
  string as UTF-8 (so that, for instance,
  @rhombus(llvm.StringConstant("hi\0")) is a C string).
}

@doc(
  class llvm.CastConstant(
    op :: llvm.CastOp,
    value :: llvm.Constant,
    type :: llvm.Type,
  ):
    implements llvm.Constant
  class llvm.BinaryConstant(
    op :: llvm.BinaryOp,
    lhs :: llvm.Constant,
    rhs :: llvm.Constant,
    ~flags: flags :: Set.of(llvm.BinaryFlag) = Set{},
  ):
    implements llvm.Constant
){
  Constant expressions of casts and binary operations, as
  for the instructions @rhombus(llvm.Cast, ~class) and
  @rhombus(llvm.Binary, ~class) (without fast-math flags).
  The type of an @rhombus(llvm.BinaryConstant, ~class) is
  that of its operands, which must be the same integer type
  or vector of integers.

  The @rhombus(op) must be one that LLVM 23 still has as a
  constant expression, and the constructor fails with an
  error otherwise: for a cast, @rhombus(#'trunc),
  @rhombus(#'ptrtoint), @rhombus(#'ptrtoaddr),
  @rhombus(#'inttoptr), @rhombus(#'bitcast), or
  @rhombus(#'addrspacecast); and for a binary operation,
  @rhombus(#'add), @rhombus(#'sub), or @rhombus(#'xor),
  where only the first two can have @rhombus(flags)
  (@rhombus(#'nuw) or @rhombus(#'nsw)).
}

@doc(
  class llvm.GepConstant(
    source_type :: llvm.Type,
    base :: llvm.Constant,
    indices :: List.of(llvm.Constant) = [],
    ~flags: flags :: Set.of(llvm.GepFlag) = Set{},
    ~inrange: inrange :: maybe(llvm.InRange) = #false,
  ):
    implements llvm.Constant
  class llvm.InRange(
    start :: Int,
    end :: Int,
    ~bits: bits :: Int.in(1, 8388608) = 64,
  )
){
  A constant expression of a GEP, as for the instruction
  @rhombus(llvm.Gep, ~class). LLVM 23 has no constant
  expressions of GEPs whose @rhombus(source_type) is
  scalable (i.e., a scalable vector type or scalable target
  extension type, or a struct or array type that contains
  one); the constructor fails with an error for such a type,
  or encoding does if the scalable type is within an
  identified struct.

  The @rhombus(inrange), if any, corresponds to
  @tt{inrange(@italic{start}, @italic{end})} in textual IR:
  loads and stores through the result (or through pointers
  derived from it) are defined only at offsets from the
  result from the @rhombus(llvm.InRange.start) (inclusive) to
  the @rhombus(llvm.InRange.end) (exclusive). This permits an
  optimizer to split the global value into which the result
  points, and C++ compilers accordingly use it for every
  reference to a vtable in optimized code. The bounds are
  signed integers of @rhombus(llvm.InRange.bits) bits, which
  should be the index width of the @rhombus(base)'s address
  space (as the module's data layout gives it; that is, 64
  unless the data layout says otherwise). The constructor of
  @rhombus(llvm.InRange, ~class) fails with an error unless
  the @rhombus(start) is less than the @rhombus(end) and both
  fit that width.

  @margin_note{LLVM itself represents an @tt{inrange} as a
  @tt{ConstantRange}, which can also be empty or wrap around;
  textual IR cannot express such ranges, however, and neither
  can this library.}
}

@doc(
  class llvm.ExtractElementConstant(
    vec :: llvm.Constant,
    index :: llvm.Constant,
  ):
    implements llvm.Constant
  class llvm.InsertElementConstant(
    vec :: llvm.Constant,
    value :: llvm.Constant,
    index :: llvm.Constant,
  ):
    implements llvm.Constant
  class llvm.ShuffleVectorConstant(
    v1 :: llvm.Constant,
    v2 :: llvm.Constant,
    mask :: List.of(maybe(Nat)),
  ):
    implements llvm.Constant
){
  Constant expressions of the vector operations, as for the
  instructions @rhombus(llvm.ExtractElement, ~class),
  @rhombus(llvm.InsertElement, ~class), and
  @rhombus(llvm.ShuffleVector, ~class). Encoding fails with
  an error unless @rhombus(vec), @rhombus(v1), and
  @rhombus(v2) are vectors (the last two of the same type),
  the inserted @rhombus(value) has their element type, the
  @rhombus(index) is an integer (of any width), and the
  @rhombus(mask) is valid: it cannot be empty, each of its
  elements must be less than the total number of elements of
  @rhombus(v1) and @rhombus(v2), and the mask of scalable
  vectors must be all @rhombus(0) or all @rhombus(#false).
  (Decoding limits the length of a mask as it does for an
  @rhombus(llvm.ShuffleVector, ~class).)

  LLVM folds these expressions where it can, and so they
  mostly occur with scalable vectors, whose number of
  elements is unknown. In particular, LLVM represents
  @tt{splat (i32 1)} of the type @tt{<vscale x 4 x i32>} as
  the following (see @secref("llvm-normalization")):

  @rhombusblock(
    def t = llvm.VectorType(4, llvm.i32, ~scalable: #true)
    llvm.ShuffleVectorConstant(
      llvm.InsertElementConstant(
        llvm.PoisonConstant(t),
        llvm.IntConstant(llvm.i32, 1),
        llvm.IntConstant(llvm.i64, 0)),
      llvm.PoisonConstant(t),
      [0, 0, 0, 0])
  )
}

@doc(
  class llvm.InlineAsm(
    type :: llvm.FunctionType,
    asm :: Bytes || ReadableString,
    constraints :: String = "",
    ~side_effects: side_effects :: Boolean = #false,
    ~align_stack: align_stack :: Boolean = #false,
    ~intel_dialect: intel_dialect :: Boolean = #false,
    ~can_throw: can_throw :: Boolean = #false,
  ):
    implements llvm.Constant
){
  Inline assembly, which can only be the callee of an
  @rhombus(llvm.Call, ~class),
  @rhombus(llvm.Invoke, ~class), or
  @rhombus(llvm.CallBr, ~class) (encoding fails with an
  error otherwise), and which has the type @tt{ptr}. The
  @rhombus(type) is the function type of the call, and the
  @rhombus(asm) and @rhombus(constraints) are the assembly
  code and the constraint string; the flags correspond to
  the keywords @tt{sideeffect}, @tt{alignstack},
  @tt{inteldialect}, and @tt{unwind} of textual IR,
  respectively.
}

@doc(
  class llvm.BlockAddressConstant(
    function :: llvm.GlobalRef,
    block :: llvm.LocalName,
  ):
    implements llvm.Constant
){
  The address of the block named @rhombus(block) in the
  @rhombus(function) (@tt{blockaddress(@"@"f, %bb)} in
  textual IR), which has the type of the
  @rhombus(function)'s reference; that is, @tt{ptr} in the
  function's address space. This corresponds to GNU C's
  @tt{&&label}; its behavior is defined only as the address
  of an @rhombus(llvm.IndirectBr, ~class) or in a comparison
  with @tt{null}.

  The @rhombus(function) must refer to a function
  definition, and the @rhombus(block) to one of its blocks
  other than its entry block (which no branch can target);
  encoding fails with an error otherwise. A
  @rhombus(llvm.BlockAddressConstant, ~class) can appear
  anywhere that another constant can, such as in the
  initializer of a global variable or in a different
  function from the one that it refers to.
}

@doc(
  class llvm.DsoLocalEquivalent(global :: llvm.GlobalRef):
    implements llvm.Constant
  class llvm.NoCfiConstant(global :: llvm.GlobalRef):
    implements llvm.Constant
){
  A function that is equivalent to the @rhombus(global)
  but always defined in the current linkage unit
  (@tt{dso_local_equivalent @"@"f} in textual IR), as for
  the relative vtables of C++; and a reference to the
  @rhombus(global) itself, rather than to the jump table
  that control-flow integrity puts in its place
  (@tt{no_cfi @"@"f}), respectively. Each has the type of
  the @rhombus(global)'s reference.

  The @rhombus(global) should be a function (or, for
  @tt{dso_local_equivalent}, an alias of one); LLVM's parser
  of textual IR checks this for @tt{dso_local_equivalent},
  but neither its bitcode reader nor its verifier does, and
  neither does encoding.
}

@doc(
  class llvm.PtrAuthConstant(
    pointer :: llvm.Constant,
    key :: Int.in(0, 0xFFFFFFFF),
    ~discriminator: discriminator :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~addr_discriminator: addr_discriminator :: llvm.Constant = llvm.NullConstant(llvm.ptr),
    ~deactivation_symbol: deactivation_symbol :: llvm.Constant = llvm.NullConstant(llvm.ptr),
  ):
    implements llvm.Constant
){
  The @rhombus(pointer) signed with the @rhombus(key) (an
  @tt{i32} in textual IR), the integer
  @rhombus(discriminator) (an @tt{i64}), and the
  @rhombus(addr_discriminator), as for pointer
  authentication on AArch64; this corresponds to
  @tt{ptrauth (ptr @italic{pointer}, i32 @italic{key}, i64
  @italic{discriminator}, ptr @italic{addr_discriminator},
  ptr @italic{deactivation_symbol})}, and has the type of
  the @rhombus(pointer). The @rhombus(deactivation_symbol),
  unless it is null, is a symbol that disables the signing
  if it is defined (as the AArch64 psABI describes).

  The @rhombus(pointer), @rhombus(addr_discriminator), and
  @rhombus(deactivation_symbol) must be pointers; encoding
  fails with an error otherwise.
}

@//=============================================================================
@section(~tag: "llvm-metadata"){Metadata}

@doc(
  class llvm.MDNode(
    elements :: List.of(llvm.MDElement) = [],
    ~distinct: distinct :: Boolean = #false)
  annot.macro 'llvm.MDElement'
){
  A metadata tuple (@tt{!{ ... }}, or @tt{distinct !{ ... }}
  when @rhombus(distinct)), and an element of one. An
  element is a byte string (an @tt{MDString}), a natural
  number
  (the @tech{metadata index} of a node), a @tech{constant}
  (as metadata), or @rhombus(#false) (@tt{null}); the
  @rhombus(llvm.MDElement, ~annot) annotation is satisfied
  by any of those.

  LLVM merges uniqued (i.e., non-distinct) nodes with the
  same elements, so that its reader would make one node of
  two equal uniqued nodes at different
  @tech(~key: "metadata index"){metadata indices}; encoding
  therefore fails with an error if a module has any.
  Conversely, since LLVM writes each uniqued node once,
  decoding never gives such a module.
}

@doc(
  class llvm.NamedMetadata(name :: Bytes || ReadableString, nodes :: List.of(Nat) = [])
){
  Named metadata (@tt{!@italic{name} = !{ ... }}), which
  lists nodes by their
  @tech(~key: "metadata index"){metadata indices}.
}

@doc(
  class llvm.MetadataValue(md :: llvm.MDOperand):
    implements llvm.Value
){
  Metadata as an operand (@tt{metadata ...} in textual IR),
  which is a string, the @tech{metadata index} of a node, a
  @tech{constant}, as for an
  @rhombus(llvm.MDElement, ~annot), or
  @tech{function-local metadata} (see
  @rhombus(llvm.MDOperand, ~annot)). Metadata can only be an
  argument of a call (or invoke), as is common for
  intrinsics, or an input of an
  @rhombus(llvm.OperandBundle, ~class); encoding fails with
  an error otherwise. An argument is usually for a parameter
  of type @rhombus(#'metadata), but it can also be a
  variadic argument, with the caveat described for
  @rhombus(llvm.Call, ~class).
}

@//=============================================================================
@section(~tag: "llvm-debug-info"){Debug Information}

Debug information (as produced by @tt{clang -g}) is metadata
in the form of @deftech{specialized nodes}, such as
@tt{!DISubprogram(...)} and @tt{!DILocation(...)} in textual
IR, each of which this library represents as an instance of
the class of the same name (e.g.,
@rhombus(llvm.DISubprogram, ~class)). A specialized node is
kept in @rhombus(llvm.Module.metadata) like any other node,
and is referred to by its @tech{metadata index} in the same
way; in particular, the @tt{!dbg} attachments of global
variables and functions are ordinary attachments, of the
kind @rhombus("dbg"). @secref("llvm-debug") describes the
debug locations and debug records of instructions.

The fields of each class correspond to those of the node in
textual IR, in snake case (e.g., @rhombus(inlined_at) for
@tt{inlinedAt}); the fields that textual IR requires are
positional arguments of a constructor, and the others are
keyword arguments, whose defaults are LLVM's. More
specifically:
@itemlist(
  @item{A field that refers to other metadata is an
  @rhombus(llvm.MDElement, ~annot), as for the elements of
  an @rhombus(llvm.MDNode, ~class), with @rhombus(#false)
  for @tt{null}; textual IR spells most of them as
  @tt{!@italic{n}}, but some (such as @tt{extraData}) can
  also be constants, and some (such as the scopes and base
  types of types) can also be strings, which identify types
  by their @tt{identifier}s.},

  @item{A field that LLVM keeps as a string is a byte
  string, where @rhombus(#"") means @tt{null}; LLVM
  keeps such strings @deftech{canonical}, i.e., null rather
  than empty. The @rhombus(llvm.DIFile.source) is an
  exception, since it distinguishes an empty file from
  none.},

  @item{Sizes and offsets (as well as the bounds of
  subranges) are metadata, rather than numbers, so that they
  can also be variables or expressions; a number of bits is
  therefore an @rhombus(llvm.IntConstant, ~class) of type
  @tt{i64}, such as @rhombus(llvm.IntConstant(llvm.i64, 32))
  for @tt{size: 32}.},

  @item{Other numbers are natural numbers of at most 32
  bits, unless their annotations say otherwise; DWARF
  constants (such as tags) are symbols where LLVM names
  them, and flags are sets of symbols (see
  @secref("llvm-debug-info-enums")).})

Each node is uniqued, unless its @rhombus(distinct) field is
@rhombus(#true) (for @tt{distinct !DI@italic{...}(...)}),
except that an @rhombus(llvm.DICompileUnit, ~class) and an
@rhombus(llvm.DIAssignID, ~class) are always distinct, and a
definition (i.e., an @rhombus(llvm.DISubprogram, ~class)
whose flags include @rhombus(#'definition)) must be
distinct. As with tuples, LLVM merges equal uniqued nodes,
and encoding therefore fails with an error if a module has
two at different @tech(~key: "metadata index"){metadata
indices}. LLVM's notion of equality is broader for an ``ODR
member'' of a composite type with an @tt{identifier} (i.e.,
whose name is unique across a program, by C++'s
one-definition rule), however: it considers equal two
@rhombus(#'member)s of such a type with the same name, and
two declarations of subprograms in such a type with the same
linkage name and template parameters, whatever their other
fields, and encoding likewise fails with an error for two
such members or declarations.

Encoding checks specialized nodes only as far as their
records require, like the other parts of a module; that is,
it checks that each operand refers to something, but not
that it refers to something of the right class, which LLVM's
verifier (e.g., @tt{opt -passes=verify}) reports.

@doc(
  interface llvm.SpecializedMDNode
  annot.macro 'llvm.AnyMDNode'
){
  An interface that every class of a @tech{specialized node}
  implements, and an annotation that is satisfied by a node
  of either form: an @rhombus(llvm.MDNode, ~class), or an
  @rhombus(llvm.SpecializedMDNode, ~annot).
}

@//=============================================================================
@subsection(~tag: "llvm-debug-info-scopes"){Compile Units, Files, and Scopes}

@doc(
  class llvm.DICompileUnit(
    file :: llvm.MDElement,
    ~language: language :: maybe(llvm.DwarfLang) = #false,
    ~source_language_name: source_language_name :: maybe(llvm.DwarfLName) = #false,
    ~source_language_version: source_language_version :: Int.in(0, 0xFFFFFFFF) = 0,
    ~producer: producer :: Bytes || ReadableString = #"",
    ~is_optimized: is_optimized :: Boolean = #false,
    ~flags: flags :: Bytes || ReadableString = #"",
    ~runtime_version: runtime_version :: Int.in(0, 0xFFFFFFFF) = 0,
    ~split_debug_filename: split_debug_filename :: Bytes || ReadableString = #"",
    ~emission_kind: emission_kind :: llvm.DIEmissionKind = #'no_debug,
    ~enums: enums :: llvm.MDElement = #false,
    ~retained_types: retained_types :: llvm.MDElement = #false,
    ~globals: globals :: llvm.MDElement = #false,
    ~imports: imports :: llvm.MDElement = #false,
    ~macros: macros :: llvm.MDElement = #false,
    ~dwo_id: dwo_id :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~split_debug_inlining: split_debug_inlining :: Boolean = #true,
    ~debug_info_for_profiling: debug_info_for_profiling :: Boolean = #false,
    ~name_table_kind: name_table_kind :: llvm.DINameTableKind = #'default,
    ~ranges_base_address: ranges_base_address :: Boolean = #false,
    ~sysroot: sysroot :: Bytes || ReadableString = #"",
    ~sdk: sdk :: Bytes || ReadableString = #"",
    ~dialect: dialect :: maybe(llvm.DwarfDialect) = #false)
  property (cu :: llvm.DICompileUnit).distinct :: Boolean
){
  A compile unit (@tt{!DICompileUnit(...)}), which is always
  distinct; the @rhombus(llvm.DICompileUnit.distinct)
  property is therefore always @rhombus(#true). The
  @rhombus(enums), @rhombus(retained_types),
  @rhombus(globals), @rhombus(imports), and @rhombus(macros)
  are tuples of the corresponding nodes, and the
  @rhombus(flags) is the string of command-line flags (not
  DIFlags).

  The source language is either an unversioned DWARF
  language (the @rhombus(language), such as @rhombus(#'C11))
  or a versioned name (the @rhombus(source_language_name),
  such as @rhombus(#'C), with its
  @rhombus(source_language_version), as in DWARF 6), and the
  constructor requires exactly one of them; it also requires
  the @rhombus(language), if any, to be at most
  @rhombus(0xFFFF), and the
  @rhombus(source_language_version) to be 0 without a
  @rhombus(source_language_name).
}

@doc(
  class llvm.DIFile(
    filename :: Bytes || ReadableString,
    directory :: Bytes || ReadableString,
    ~checksum_kind: checksum_kind :: maybe(llvm.DIChecksumKind) = #false,
    ~checksum: checksum :: Bytes || ReadableString = #"",
    ~source: source :: maybe(Bytes || ReadableString) = #false,
    ~distinct: distinct :: Boolean = #false)
){
  A source file (@tt{!DIFile(...)}). A checksum has both a
  kind and a value, or neither, and the constructor rejects
  a @rhombus(checksum_kind) without a @rhombus(checksum) (or
  vice versa). Unlike other strings, the @rhombus(source)
  (the file's contents, as embedded with @tt{clang
  -gembed-source}) distinguishes @rhombus(#"") (an empty
  file) from @rhombus(#false) (none).
}

@doc(
  class llvm.DISubprogram(
    type :: llvm.MDElement,
    ~scope: scope :: llvm.MDElement = #false,
    ~name: name :: Bytes || ReadableString = #"",
    ~linkage_name: linkage_name :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope_line: scope_line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~containing_type: containing_type :: llvm.MDElement = #false,
    ~virtual_index: virtual_index :: Int.in(0, 0xFFFFFFFF) = 0,
    ~this_adjustment: this_adjustment :: Int.in(-0x80000000, 0x7FFFFFFF) = 0,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~sp_flags: sp_flags :: Set.of(llvm.DISPFlag) = Set{},
    ~unit: unit :: llvm.MDElement = #false,
    ~template_params: template_params :: llvm.MDElement = #false,
    ~declaration: declaration :: llvm.MDElement = #false,
    ~retained_nodes: retained_nodes :: llvm.MDElement = #false,
    ~thrown_types: thrown_types :: llvm.MDElement = #false,
    ~annotations: annotations :: llvm.MDElement = #false,
    ~target_func_name: target_func_name :: Bytes || ReadableString = #"",
    ~key_instructions: key_instructions :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false)
){
  A subprogram (@tt{!DISubprogram(...)}), i.e., a function,
  which is attached to the function that it describes (as
  @rhombus("dbg")) when it is a definition. The
  @rhombus(type) is its
  @rhombus(llvm.DISubroutineType, ~class); the
  @rhombus(sp_flags) are its subprogram-specific flags
  (@tt{spFlags}), which subsume the @tt{isLocal},
  @tt{isDefinition}, @tt{isOptimized}, and @tt{virtuality}
  fields that textual IR also accepts; and the
  @rhombus(retained_nodes) are the local variables, labels,
  and the like that it keeps.

  A definition, whose @rhombus(sp_flags) include
  @rhombus(#'definition), must be distinct (as LLVM
  requires), and the constructor rejects one that isn't.
}

@doc(
  class llvm.DILexicalBlock(
    scope :: llvm.MDElement,
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~column: column :: Int.in(0, 0xFFFF) = 0,
    ~distinct: distinct :: Boolean = #false)
  class llvm.DILexicalBlockFile(
    scope :: llvm.MDElement,
    discriminator :: Int.in(0, 0xFFFFFFFF),
    ~file: file :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
){
  A lexical block (@tt{!DILexicalBlock(...)}), and a part of
  one in another file or with a discriminator
  (@tt{!DILexicalBlockFile(...)}).
}

@doc(
  class llvm.DINamespace(
    scope :: llvm.MDElement,
    ~name: name :: Bytes || ReadableString = #"",
    ~export_symbols: export_symbols :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false)
  class llvm.DIModule(
    scope :: llvm.MDElement,
    name :: Bytes || ReadableString,
    ~config_macros: config_macros :: Bytes || ReadableString = #"",
    ~include_path: include_path :: Bytes || ReadableString = #"",
    ~apinotes: apinotes :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~is_decl: is_decl :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false)
  class llvm.DICommonBlock(
    scope :: llvm.MDElement,
    ~declaration: declaration :: llvm.MDElement = #false,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~distinct: distinct :: Boolean = #false)
){
  A namespace (@tt{!DINamespace(...)}), where
  @rhombus(export_symbols) is for an inline namespace; a
  module (@tt{!DIModule(...)}), as of Clang or Fortran; and
  a Fortran common block (@tt{!DICommonBlock(...)}).
}

@//=============================================================================
@subsection(~tag: "llvm-debug-info-types"){Types}

@doc(
  class llvm.DIBasicType(
    ~tag: tag :: llvm.DwarfTag = #'base_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope :: llvm.MDElement = #false,
    ~size: size :: llvm.MDElement = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~data_size: data_size :: Int.in(0, 0xFFFFFFFF) = 0,
    ~encoding: encoding :: llvm.DwarfEncoding = 0,
    ~num_extra_inhabitants: num_extra_inhabitants :: Int.in(0, 0xFFFFFFFF) = 0,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~distinct: distinct :: Boolean = #false)
  class llvm.DIFixedPointType(
    ~tag: tag :: llvm.DwarfTag = #'base_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope :: llvm.MDElement = #false,
    ~size: size :: llvm.MDElement = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~encoding: encoding :: llvm.DwarfEncoding = 0,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~kind: kind :: llvm.DIFixedPointKind = #'binary,
    ~factor: factor :: Int.in(-0x80000000, 0x7FFFFFFF) = 0,
    ~numerator: numerator :: llvm.IntConstant = llvm.IntConstant(llvm.i1, 0),
    ~denominator: denominator :: llvm.IntConstant = llvm.IntConstant(llvm.i1, 0),
    ~distinct: distinct :: Boolean = #false)
  class llvm.DIStringType(
    ~tag: tag :: llvm.DwarfTag = #'string_type,
    ~name: name :: Bytes || ReadableString = #"",
    ~string_length: string_length :: llvm.MDElement = #false,
    ~string_length_expression: string_length_expression :: llvm.MDElement = #false,
    ~string_location_expression: string_location_expression :: llvm.MDElement = #false,
    ~size: size :: llvm.MDElement = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~encoding: encoding :: llvm.DwarfEncoding = 0,
    ~distinct: distinct :: Boolean = #false)
){
  A basic type (@tt{!DIBasicType(...)}), such as @tt{int}; a
  fixed-point type (@tt{!DIFixedPointType(...)}), as of Ada;
  and a string type (@tt{!DIStringType(...)}), as of
  Fortran.

  The @rhombus(numerator) and @rhombus(denominator) of a
  rational fixed-point type are integers of a width, as LLVM
  keeps them (its @tt{APInt}s): each is an
  @rhombus(llvm.IntConstant, ~class) of an
  @rhombus(llvm.IntType, ~class), whose value is unsigned,
  as usual (see @rhombus(llvm.IntConstant.signed_value)),
  and the constructor rejects one of another type. The width
  is part of the value; for instance, @tt{llvm-as} gives
  @tt{numerator: 1234} the width 11, as the defaults of 0
  have the width 1.
}

@doc(
  class llvm.DIDerivedType(
    tag :: llvm.DwarfTag,
    base_type :: llvm.MDElement,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope :: llvm.MDElement = #false,
    ~size: size :: llvm.MDElement = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~offset: offset :: llvm.MDElement = #false,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~extra_data: extra_data :: llvm.MDElement = #false,
    ~dwarf_address_space: dwarf_address_space :: maybe(Int.in(0, 0xFFFFFFFF)) = #false,
    ~annotations: annotations :: llvm.MDElement = #false,
    ~ptr_auth: ptr_auth :: maybe(llvm.DIPtrAuthData) = #false,
    ~distinct: distinct :: Boolean = #false)
  class llvm.DIPtrAuthData(
    key :: Int.in(0, 15),
    ~is_address_discriminated: is_address_discriminated :: Boolean = #false,
    ~extra_discriminator: extra_discriminator :: Int.in(0, 0xFFFF) = 0,
    ~isa_pointer: isa_pointer :: Boolean = #false,
    ~authenticates_null_values: authenticates_null_values :: Boolean = #false)
){
  A type derived from another (@tt{!DIDerivedType(...)}),
  which is its @rhombus(base_type); depending on its
  @rhombus(tag), it is a pointer, reference, @tt{typedef},
  qualified type, member, inheritance, or the like. The
  @rhombus(dwarf_address_space), if any, is that of the
  memory that a pointer refers to.

  The @rhombus(ptr_auth) is the pointer-authentication data
  of an @rhombus(#'LLVM_ptrauth_type) (whose fields are the
  @tt{ptrAuth@italic{...}} fields of textual IR), which LLVM
  keeps @italic{in place of} the alignment; accordingly, the
  constructor of @rhombus(llvm.DIDerivedType, ~class)
  rejects pointer-authentication data with another tag, and
  an alignment other than 0 with that tag. Bitcode
  represents the absence of the data as 0, so the
  constructor of @rhombus(llvm.DIPtrAuthData, ~class)
  rejects data whose fields are all zero (or
  @rhombus(#false)).
}

@doc(
  class llvm.DICompositeType(
    tag :: llvm.DwarfTag,
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope :: llvm.MDElement = #false,
    ~base_type: base_type :: llvm.MDElement = #false,
    ~size: size :: llvm.MDElement = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~offset: offset :: llvm.MDElement = #false,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~elements: elements :: llvm.MDElement = #false,
    ~runtime_lang: runtime_lang :: llvm.DwarfLang = 0,
    ~enum_kind: enum_kind :: maybe(llvm.DwarfEnumKind) = #false,
    ~vtable_holder: vtable_holder :: llvm.MDElement = #false,
    ~template_params: template_params :: llvm.MDElement = #false,
    ~identifier: identifier :: Bytes || ReadableString = #"",
    ~discriminator: discriminator :: llvm.MDElement = #false,
    ~data_location: data_location :: llvm.MDElement = #false,
    ~associated: associated :: llvm.MDElement = #false,
    ~allocated: allocated :: llvm.MDElement = #false,
    ~rank: rank :: llvm.MDElement = #false,
    ~annotations: annotations :: llvm.MDElement = #false,
    ~num_extra_inhabitants: num_extra_inhabitants :: Int.in(0, 0xFFFFFFFF) = 0,
    ~specification: specification :: llvm.MDElement = #false,
    ~bit_stride: bit_stride :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
){
  A composite type (@tt{!DICompositeType(...)}): depending
  on its @rhombus(tag), a structure, class, union,
  enumeration, array, variant part, or the like, whose
  @rhombus(elements) is a tuple of its members, enumerators,
  or subranges. The @rhombus(identifier), if any, is a name
  of the type that is unique across a program (such as the
  mangled name of a C++ class), by which other nodes can
  refer to it as a string, and which makes the type's
  members ODR members.
}

@doc(
  class llvm.DISubroutineType(
    types :: llvm.MDElement,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~cc: cc :: llvm.DwarfCC = 0,
    ~distinct: distinct :: Boolean = #false)
){
  The type of a subprogram (@tt{!DISubroutineType(...)}),
  whose @rhombus(types) is a tuple of its result type (or
  @rhombus(#false) for @tt{void}) followed by its
  parameters' types.
}

@doc(
  class llvm.DISubrange(
    ~count: count :: llvm.MDElement = #false,
    ~lower_bound: lower_bound :: llvm.MDElement = #false,
    ~upper_bound: upper_bound :: llvm.MDElement = #false,
    ~stride: stride :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
  class llvm.DIGenericSubrange(
    ~count: count :: llvm.MDElement = #false,
    ~lower_bound: lower_bound :: llvm.MDElement = #false,
    ~upper_bound: upper_bound :: llvm.MDElement = #false,
    ~stride: stride :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
  class llvm.DISubrangeType(
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~scope: scope :: llvm.MDElement = #false,
    ~base_type: base_type :: llvm.MDElement = #false,
    ~size: size :: llvm.MDElement = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~lower_bound: lower_bound :: llvm.MDElement = #false,
    ~upper_bound: upper_bound :: llvm.MDElement = #false,
    ~stride: stride :: llvm.MDElement = #false,
    ~bias: bias :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
){
  A subrange of an array type (@tt{!DISubrange(...)}), a
  generic one, whose bounds are expressions
  (@tt{!DIGenericSubrange(...)}), and a subrange type, as of
  Ada or Pascal (@tt{!DISubrangeType(...)}). Each bound is a
  variable, an expression, or a number, which is an
  @rhombus(llvm.IntConstant, ~class) of type @tt{i64} (and,
  for @tt{count: 4} in textual IR,
  @rhombus(llvm.IntConstant(llvm.i64, 4))).
}

@doc(
  class llvm.DIEnumerator(
    name :: Bytes || ReadableString,
    value :: llvm.IntConstant,
    ~is_unsigned: is_unsigned :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false)
){
  An enumerator of an enumeration (@tt{!DIEnumerator(...)}),
  whose @rhombus(value) is an integer of a width, as for the
  numerator of an @rhombus(llvm.DIFixedPointType, ~class);
  that is, an @rhombus(llvm.IntConstant, ~class) of an
  @rhombus(llvm.IntType, ~class), whose value is unsigned
  (but which @rhombus(is_unsigned) says how to interpret).
  The width is part of the value; Clang gives an enumerator
  the width of its enumeration's underlying type, whereas
  @tt{llvm-as} gives it the fewest bits that hold its value.
}

@doc(
  class llvm.DITemplateTypeParameter(
    type :: llvm.MDElement,
    ~name: name :: Bytes || ReadableString = #"",
    ~defaulted: defaulted :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false)
  class llvm.DITemplateValueParameter(
    value :: llvm.MDElement,
    ~tag: tag :: llvm.DwarfTag = #'template_value_parameter,
    ~name: name :: Bytes || ReadableString = #"",
    ~type: type :: llvm.MDElement = #false,
    ~defaulted: defaulted :: Boolean = #false,
    ~distinct: distinct :: Boolean = #false)
){
  A template type parameter
  (@tt{!DITemplateTypeParameter(...)}) and a template value
  parameter (@tt{!DITemplateValueParameter(...)}), which,
  depending on its @rhombus(tag), can also be a template
  template parameter or a parameter pack.
}

@doc(
  class llvm.DIObjCProperty(
    ~name: name :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~setter: setter :: Bytes || ReadableString = #"",
    ~getter: getter :: Bytes || ReadableString = #"",
    ~attributes: attributes :: Int.in(0, 0xFFFFFFFF) = 0,
    ~type: type :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
){
  An Objective-C property (@tt{!DIObjCProperty(...)}).
}

@//=============================================================================
@subsection(~tag: "llvm-debug-info-variables"){Variables, Locations, and Other Nodes}

@doc(
  class llvm.DIGlobalVariable(
    ~name: name :: Bytes || ReadableString = #"",
    ~scope: scope :: llvm.MDElement = #false,
    ~linkage_name: linkage_name :: Bytes || ReadableString = #"",
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~type: type :: llvm.MDElement = #false,
    ~is_local: is_local :: Boolean = #false,
    ~is_definition: is_definition :: Boolean = #true,
    ~template_params: template_params :: llvm.MDElement = #false,
    ~declaration: declaration :: llvm.MDElement = #false,
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~annotations: annotations :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
  class llvm.DIGlobalVariableExpression(
    var :: llvm.MDElement,
    expr :: Bytes || ReadableString || Nat || llvm.Constant,
    ~distinct: distinct :: Boolean = #false)
){
  A global variable (@tt{!DIGlobalVariable(...)}), and the
  pairing of one with an expression for its value or
  location (@tt{!DIGlobalVariableExpression(...)}), which is
  what a global variable has as its @rhombus("dbg")
  attachment, and what a compile unit lists among its
  @rhombus(globals).

  LLVM's reader replaces a null @rhombus(expr) with an empty
  @rhombus(llvm.DIExpression, ~class), so the @rhombus(expr)
  cannot be @rhombus(#false).
}

@doc(
  class llvm.DILocalVariable(
    scope :: llvm.MDElement,
    ~name: name :: Bytes || ReadableString = #"",
    ~arg: arg :: Int.in(0, 0xFFFF) = 0,
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~type: type :: llvm.MDElement = #false,
    ~flags: flags :: Set.of(llvm.DIFlag) = Set{},
    ~align: align :: Int.in(0, 0xFFFFFFFF) = 0,
    ~annotations: annotations :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
  class llvm.DILabel(
    scope :: llvm.MDElement,
    name :: Bytes || ReadableString,
    file :: llvm.MDElement,
    line :: Int.in(0, 0xFFFFFFFF),
    ~column: column :: Int.in(0, 0xFFFFFFFF) = 0,
    ~is_artificial: is_artificial :: Boolean = #false,
    ~coro_suspend_idx: coro_suspend_idx :: maybe(Int.in(0, 0xFFFFFFFF)) = #false,
    ~distinct: distinct :: Boolean = #false)
){
  A local variable (@tt{!DILocalVariable(...)}), which is
  the parameter numbered @rhombus(arg) (from 1) unless
  @rhombus(arg) is 0, and a label (@tt{!DILabel(...)}).
}

@doc(
  class llvm.DILocation(
    scope :: Bytes || ReadableString || Nat || llvm.Constant,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~column: column :: Int.in(0, 0xFFFF) = 0,
    ~inlined_at: inlined_at :: llvm.MDElement = #false,
    ~is_implicit_code: is_implicit_code :: Boolean = #false,
    ~atom_group: atom_group :: Int.in(0, 0x1FFFFFFFFFFFFFFF) = 0,
    ~atom_rank: atom_rank :: Int.in(0, 7) = 0,
    ~distinct: distinct :: Boolean = #false)
){
  A source location (@tt{!DILocation(...)}) within a
  @rhombus(scope), which bitcode cannot represent as null;
  the @rhombus(inlined_at) is the location into which the
  scope was inlined, if any. The @rhombus(atom_group) and
  @rhombus(atom_rank) are those of ``key instructions''.

  A location node can be in a module's metadata in its own
  right (e.g., as the @rhombus(inlined_at) of another), but
  the debug locations of instructions, which refer to such
  nodes, are not currently supported.
}

@doc(
  class llvm.DIExpression(
    elements :: List.of(Int.in(0, 0xFFFFFFFFFFFFFFFF)) = [],
    ~distinct: distinct :: Boolean = #false)
){
  A DWARF expression (@tt{!DIExpression(...)}), whose
  @rhombus(elements) are its operations and their operands,
  as numbers; for instance, @tt{!DIExpression(DW_OP_constu,
  42, DW_OP_stack_value)} has the elements
  @rhombus([0x10, 42, 0x9F]). @tt{llvm-dis} prints an
  expression where it is used, rather than as a numbered
  node; an expression nevertheless has a @tech{metadata
  index} of its own.
}

@doc(
  class llvm.DIImportedEntity(
    tag :: llvm.DwarfTag,
    scope :: llvm.MDElement,
    ~entity: entity :: llvm.MDElement = #false,
    ~file: file :: llvm.MDElement = #false,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~name: name :: Bytes || ReadableString = #"",
    ~elements: elements :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
){
  An imported entity (@tt{!DIImportedEntity(...)}), such as
  a C++ @tt{using} declaration or directive, depending on
  its @rhombus(tag).
}

@doc(
  class llvm.DIMacro(
    type :: llvm.DwarfMacinfo,
    name :: Bytes || ReadableString,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~value: value :: Bytes || ReadableString = #"",
    ~distinct: distinct :: Boolean = #false)
  class llvm.DIMacroFile(
    file :: llvm.MDElement,
    ~type: type :: llvm.DwarfMacinfo = #'start_file,
    ~line: line :: Int.in(0, 0xFFFFFFFF) = 0,
    ~nodes: nodes :: llvm.MDElement = #false,
    ~distinct: distinct :: Boolean = #false)
){
  A macro definition or undefinition (@tt{!DIMacro(...)}),
  and the macros of an included file
  (@tt{!DIMacroFile(...)}), whose @rhombus(nodes) is a tuple
  of them.
}

@doc(
  class llvm.DIAssignID()
  property (id :: llvm.DIAssignID).distinct :: Boolean
){
  An assignment ID (@tt{distinct !DIAssignID()}), which
  links stores to the debug records of the assignments that
  they implement, and is attached to the former (as
  @rhombus("DIAssignID")). It is always distinct, so the
  @rhombus(llvm.DIAssignID.distinct) property is always
  @rhombus(#true), and has no fields; LLVM tells assignment
  IDs apart by identity alone, as the different
  @tech(~key: "metadata index"){metadata indices} of a
  module do, so all @rhombus(llvm.DIAssignID, ~class)s are
  equal.
}

@doc(
  class llvm.GenericDINode(
    tag :: llvm.DwarfTag,
    ~header: header :: Bytes || ReadableString = #"",
    ~operands: operands :: List.of(llvm.MDElement) = [],
    ~distinct: distinct :: Boolean = #false)
){
  A node with a DWARF tag but no specialized form
  (@tt{!GenericDINode(...)}), which LLVM reserves for
  experiments.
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
them. As with calling conventions, a constant that has a
name is a symbol in @tech{normal form}.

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
  moves it there. A set that breaks these rules does not
  satisfy the annotation
  @rhombus(Set.of(llvm.DIFlag), ~annot) of a constructor.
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
  (or, for string attributes, the same key); encoding fails
  with an error otherwise.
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

  Encoding fails with an error if an attribute's kind does
  not belong to its form; more specifically, the kind of an
  @rhombus(llvm.IntAttr, ~class) must be one of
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
  byte; encoding fails with an error otherwise.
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
  (exclusive), wrapping around. As with an
  @rhombus(llvm.IntConstant, ~class), the constructor
  accepts any integers as bounds and keeps them modulo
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
  empty; encoding fails with an error otherwise.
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
@section(~tag: "llvm-instructions"){Instructions}

@doc(
  class llvm.Instruction(
    ~name: name :: maybe(llvm.LocalName) = #false,
    ~metadata: metadata :: Map.of(String, Nat) = {},
    ~debug_loc: debug_loc :: maybe(llvm.DebugLoc) = #false,
    ~debug_records: debug_records :: List.of(llvm.DebugRecord) = [],
  ):
    nonfinal
){
  An instruction. This class is abstract, with each kind of
  instruction represented by a subclass, whose constructor
  also accepts @rhombus(~name), @rhombus(~metadata),
  @rhombus(~debug_loc), and @rhombus(~debug_records)
  arguments.

  The @rhombus(name) is the name of the instruction's
  result, or @rhombus(#false) for an instruction without
  one. An instruction has no result iff its result type is
  @rhombus(#'void) (as for an @rhombus(llvm.Store, ~class),
  or an @rhombus(llvm.Call, ~class) of a function that
  returns @rhombus(#'void)), and encoding fails with an
  error if such an instruction has a name. An instruction
  that has a result but whose @rhombus(name) is
  @rhombus(#false) is unnamed, but cannot be referred to;
  decoding gives it a number instead (see
  @secref("llvm-names")). The @rhombus(metadata) maps
  attachment kinds to @tech(~key: "metadata index"){metadata
  indices}, with only one for each kind (unlike for an
  @rhombus(llvm.GlobalVariable, ~class)). The
  @rhombus(debug_loc) is the instruction's debug location
  (@tt{!dbg} in textual IR, which is not an attachment in
  bitcode), if any, and the @rhombus(debug_records) are the
  debug records that precede the instruction (in order), as
  described in @secref("llvm-debug").

  LLVM's writer never writes a @rhombus("dbg") attachment,
  but its reader accepts one, as the instruction's debug
  location (by the node, rather than by its fields); so the
  @rhombus(metadata) of an instruction can include
  @rhombus("dbg") (whose node is then the instruction's
  location), but only if its @rhombus(debug_loc) is
  @rhombus(#false), and encoding fails with an error
  otherwise.

  An instruction's result type is not stored, but follows
  from the instruction (and the types of its operands), as
  described for each subclass. Where an instruction's
  operands must have the same type, or a type that the
  instruction implies, encoding fails with an error if they
  do not.
}

@//=============================================================================
@subsection(~tag: "llvm-terminators"){Terminators}

@doc(
  class llvm.Ret(value :: maybe(llvm.Value) = #false):
    extends llvm.Instruction
  class llvm.Unreachable():
    extends llvm.Instruction
){
  A return from a function (@tt{ret}), whose result is the
  @rhombus(value) (or which has no result, for
  @rhombus(#false)); and a marker of a point that execution
  never reaches (@tt{unreachable}), respectively.
}

@doc(
  class llvm.Br(dest :: llvm.LocalName):
    extends llvm.Instruction
  class llvm.CondBr(
    cond :: llvm.Value,
    then :: llvm.LocalName,
    else :: llvm.LocalName,
  ):
    extends llvm.Instruction
){
  An unconditional branch to the block named @rhombus(dest),
  and a conditional branch to the block named @rhombus(then)
  or @rhombus(else) according to the @rhombus(cond), which
  must be of type @rhombus(llvm.i1), respectively.
}

@doc(
  class llvm.Switch(
    value :: llvm.Value,
    default :: llvm.LocalName,
    cases :: List.of(llvm.SwitchCase) = [],
  ):
    extends llvm.Instruction
  class llvm.SwitchCase(value :: llvm.IntConstant, dest :: llvm.LocalName)
){
  A multiway branch, to the @rhombus(dest) of the case whose
  @rhombus(llvm.SwitchCase.value) is equal to the
  @rhombus(value), or else to the @rhombus(default) block.
  The @rhombus(value) must be an integer, and each case's
  value must be of the same type.
}

@doc(
  class llvm.IndirectBr(
    address :: llvm.Value,
    dests :: List.of(llvm.LocalName) = [],
  ):
    extends llvm.Instruction
){
  An indirect branch to the block at the @rhombus(address)
  (which must be a pointer), which must be one of the
  @rhombus(dests).
}

@doc(
  class llvm.Invoke(
    type :: llvm.FunctionType,
    callee :: llvm.Value,
    args :: List.of(llvm.Value),
    normal :: llvm.LocalName,
    unwind :: llvm.LocalName,
    ~cc: cc :: llvm.CallingConv = #'ccc,
    ~attributes: attributes :: llvm.AttributeList = llvm.AttributeList(),
    ~bundles: bundles :: List.of(llvm.OperandBundle) = [],
  ):
    extends llvm.Instruction
  class llvm.Resume(value :: llvm.Value):
    extends llvm.Instruction
){
  A call that can unwind, which is as for an
  @rhombus(llvm.Call, ~class), but which then branches to
  the block named @rhombus(normal) if the call returns, or
  to the block named @rhombus(unwind) (which must start with
  an @rhombus(llvm.LandingPad, ~class), or, for funclet-based
  exception handling, an @rhombus(llvm.CatchSwitch, ~class)
  or @rhombus(llvm.CleanupPad, ~class)) if it unwinds; and
  the resumption of an exception's propagation, which the
  @rhombus(value) describes (as produced by an
  @rhombus(llvm.LandingPad, ~class)), respectively.
}

@doc(
  class llvm.CallBr(
    type :: llvm.FunctionType,
    callee :: llvm.Value,
    args :: List.of(llvm.Value),
    default :: llvm.LocalName,
    indirect :: List.of(llvm.LocalName) = [],
    ~cc: cc :: llvm.CallingConv = #'ccc,
    ~attributes: attributes :: llvm.AttributeList = llvm.AttributeList(),
    ~bundles: bundles :: List.of(llvm.OperandBundle) = [],
  ):
    extends llvm.Instruction
){
  A call that can branch elsewhere than to the following
  code (@tt{callbr}), which is as for an
  @rhombus(llvm.Call, ~class), but which then branches to
  the block named @rhombus(default), or else to one of the
  @rhombus(indirect) blocks. This corresponds to GNU C's
  @tt{asm goto}: the @rhombus(callee) is then an
  @rhombus(llvm.InlineAsm, ~class), whose constraints refer
  to the @rhombus(indirect) blocks with label constraints
  (@tt{!i}), in order. LLVM also allows a few intrinsics as
  the callee, which its verifier checks.
}

@//=============================================================================
@subsection(~tag: "llvm-operations"){Operations}

@doc(
  class llvm.Binary(
    op :: llvm.BinaryOp,
    lhs :: llvm.Value,
    rhs :: llvm.Value,
    ~flags: flags :: Set.of(llvm.BinaryFlag) = Set{},
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{},
  ):
    extends llvm.Instruction
  class llvm.FNeg(
    value :: llvm.Value,
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{},
  ):
    extends llvm.Instruction
){
  A binary operation, and a floating-point negation, whose
  result has the type of its operands. The operands of an
  @rhombus(llvm.Binary, ~class) must have the same type,
  which must be floating-point (or a vector of
  floating-point numbers) if the @rhombus(op) is a
  floating-point operation, and an integer (or a vector of
  integers) otherwise; the operand of an
  @rhombus(llvm.FNeg, ~class) must be floating-point.

  The constructor of @rhombus(llvm.Binary, ~class) fails
  with an error if the @rhombus(op) cannot have the given
  @rhombus(flags) or @rhombus(fast_math) flags: the flags
  @rhombus(#'nuw) and @rhombus(#'nsw) are allowed only on
  @rhombus(#'add), @rhombus(#'sub), @rhombus(#'mul), and
  @rhombus(#'shl); @rhombus(#'exact) only on
  @rhombus(#'udiv), @rhombus(#'sdiv), @rhombus(#'lshr), and
  @rhombus(#'ashr); @rhombus(#'disjoint) only on
  @rhombus(#'or); and fast-math flags only on floating-point
  operations.
}

@doc(
  class llvm.Cast(
    op :: llvm.CastOp,
    value :: llvm.Value,
    type :: llvm.Type,
    ~flags: flags :: Set.of(llvm.CastFlag) = Set{},
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{},
  ):
    extends llvm.Instruction
){
  A conversion of the @rhombus(value) to the @rhombus(type),
  which is the type of the result.

  The constructor fails with an error if the @rhombus(op)
  cannot have the given @rhombus(flags) or
  @rhombus(fast_math) flags: the flags @rhombus(#'nuw) and
  @rhombus(#'nsw) are allowed only on @rhombus(#'trunc),
  @rhombus(#'nneg) only on @rhombus(#'zext) and
  @rhombus(#'uitofp), and fast-math flags only on
  @rhombus(#'uitofp), @rhombus(#'sitofp),
  @rhombus(#'fptrunc), and @rhombus(#'fpext). Encoding fails
  with an error if the @rhombus(op) cannot convert between
  the types (such as a @rhombus(#'zext) to a narrower type).
}

@doc(
  class llvm.ICmp(
    pred :: llvm.ICmpPredicate,
    lhs :: llvm.Value,
    rhs :: llvm.Value,
    ~samesign: samesign :: Boolean = #false,
  ):
    extends llvm.Instruction
  class llvm.FCmp(
    pred :: llvm.FCmpPredicate,
    lhs :: llvm.Value,
    rhs :: llvm.Value,
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{},
  ):
    extends llvm.Instruction
){
  A comparison of integers (or pointers) and of
  floating-point numbers, respectively, by the predicate
  @rhombus(pred). The operands must have the same type,
  which must be an integer or pointer for an
  @rhombus(llvm.ICmp, ~class), and floating-point for an
  @rhombus(llvm.FCmp, ~class) (or a vector of them). The
  result is an @rhombus(llvm.i1), or a vector of them if the
  operands are vectors.
}

@doc(
  class llvm.Select(
    cond :: llvm.Value,
    then :: llvm.Value,
    else :: llvm.Value,
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{},
  ):
    extends llvm.Instruction
){
  A choice between the @rhombus(then) and the @rhombus(else)
  according to the @rhombus(cond), which must be an
  @rhombus(llvm.i1) (or a vector of them, to choose
  elementwise). The @rhombus(then) and @rhombus(else) must
  have the same type, which is the type of the result.

  Fast-math flags are allowed only on a select whose type is
  floating-point, as LLVM's @tt{FPMathOperator} defines it
  (i.e., a floating-point type, a vector of one, or a struct
  or array, possibly nested, of a single floating-point
  type); encoding fails with an error otherwise. The same
  applies to the fast-math flags of an
  @rhombus(llvm.Phi, ~class) or @rhombus(llvm.Call, ~class).
}

@doc(
  class llvm.Phi(
    type :: llvm.Type,
    incoming :: List.of(llvm.PhiIncoming) = [],
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{},
  ):
    extends llvm.Instruction
  class llvm.PhiIncoming(value :: llvm.Value, block :: llvm.LocalName)
){
  A choice among the @rhombus(incoming) values, of the one
  whose @rhombus(llvm.PhiIncoming.block) names the
  predecessor block from which control arrived. Each value
  must be of the @rhombus(type), which is the type of the
  result.
}

@doc(
  class llvm.Freeze(value :: llvm.Value):
    extends llvm.Instruction
){
  The @rhombus(value), or else an arbitrary but fixed value
  of its type if the @rhombus(value) is @tt{undef} or
  @tt{poison} (@tt{freeze}).
}

@//=============================================================================
@subsection(~tag: "llvm-memory"){Memory}

@doc(
  class llvm.Alloca(
    type :: llvm.Type,
    ~count: count :: llvm.Value = llvm.IntConstant(llvm.i32, 1),
    ~align: align :: maybe(llvm.Alignment) = #false,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0,
    ~inalloca: inalloca :: Boolean = #false,
    ~swifterror: swifterror :: Boolean = #false,
  ):
    extends llvm.Instruction
){
  An allocation of space on the stack for @rhombus(count)
  values of the @rhombus(type), which produces a pointer in
  the @rhombus(addrspace). The @rhombus(count) must be an
  integer. Without an @rhombus(align)ment, which then
  defaults to that of the @rhombus(type), the type must have
  a size (i.e., it cannot be or contain an opaque struct,
  for instance). Encoding fails with an error otherwise.
}

@doc(
  class llvm.Load(
    type :: llvm.Type,
    ptr :: llvm.Value,
    ~align: align :: maybe(llvm.Alignment) = #false,
    ~volatile: volatile :: Boolean = #false,
    ~ordering: ordering :: llvm.Ordering = #'not_atomic,
    ~syncscope: syncscope :: String = "",
  ):
    extends llvm.Instruction
  class llvm.Store(
    value :: llvm.Value,
    ptr :: llvm.Value,
    ~align: align :: maybe(llvm.Alignment) = #false,
    ~volatile: volatile :: Boolean = #false,
    ~ordering: ordering :: llvm.Ordering = #'not_atomic,
    ~syncscope: syncscope :: String = "",
  ):
    extends llvm.Instruction
){
  A load of a value of the @rhombus(type) from the address
  @rhombus(ptr), and a store of the @rhombus(value) there,
  respectively; the @rhombus(ptr) must be a pointer. The
  access is atomic iff the @rhombus(ordering) is not
  @rhombus(#'not_atomic), and the @rhombus(syncscope) names
  its synchronization scope, where @rhombus("") is the
  system scope (the default in textual IR) and
  @rhombus("singlethread") is the single-thread scope.

  The type of the value that is loaded or stored cannot be
  @rhombus(#'void), @rhombus(#'label), @rhombus(#'metadata),
  @rhombus(#'token), @rhombus(#'x86_amx), or a function
  type, and it must have a size unless there is an
  @rhombus(align)ment, as for an
  @rhombus(llvm.Alloca, ~class). An atomic access must have
  an @rhombus(align)ment, and its @rhombus(ordering) cannot
  be @rhombus(#'release) or @rhombus(#'acq_rel) for a load,
  nor @rhombus(#'acquire) or @rhombus(#'acq_rel) for a
  store; a non-atomic access must have the
  @rhombus(syncscope) @rhombus(""). Encoding fails with an
  error otherwise.
}

@doc(
  class llvm.Fence(
    ordering :: llvm.Ordering,
    ~syncscope: syncscope :: String = "",
  ):
    extends llvm.Instruction
){
  A memory fence, whose @rhombus(ordering) must be
  @rhombus(#'acquire), @rhombus(#'release),
  @rhombus(#'acq_rel), or @rhombus(#'seq_cst) (encoding
  fails with an error otherwise), and whose
  @rhombus(syncscope) is as for @rhombus(llvm.Load, ~class).
}

@doc(
  class llvm.CmpXchg(
    ptr :: llvm.Value,
    cmp :: llvm.Value,
    new :: llvm.Value,
    success :: llvm.Ordering,
    failure :: llvm.Ordering,
    ~weak: weak :: Boolean = #false,
    ~volatile: volatile :: Boolean = #false,
    ~syncscope: syncscope :: String = "",
    ~align: align :: maybe(llvm.Alignment) = #false,
  ):
    extends llvm.Instruction
){
  An atomic compare-and-exchange, which compares the value
  at the address @rhombus(ptr) to @rhombus(cmp) and replaces
  it with @rhombus(new) if they are equal, where
  @rhombus(new) must be of the type of @rhombus(cmp). The
  result is a literal struct of the loaded value and an
  @rhombus(llvm.i1) that indicates success (i.e., of type
  @tt{{ @italic{T}, i1 }}).

  Neither ordering can be @rhombus(#'not_atomic) or
  @rhombus(#'unordered), and the @rhombus(failure) ordering
  cannot be @rhombus(#'release) or @rhombus(#'acq_rel),
  either; encoding fails with an error otherwise.
}

@doc(
  class llvm.AtomicRmw(
    op :: llvm.RmwOp,
    ptr :: llvm.Value,
    value :: llvm.Value,
    ordering :: llvm.Ordering,
    ~volatile: volatile :: Boolean = #false,
    ~syncscope: syncscope :: String = "",
    ~align: align :: maybe(llvm.Alignment) = #false,
    ~elementwise: elementwise :: Boolean = #false,
  ):
    extends llvm.Instruction
){
  An atomic read-modify-write, which replaces the value at
  the address @rhombus(ptr) with the result of the
  @rhombus(op) on it and the @rhombus(value), and which
  produces the original value (of the type of
  @rhombus(value)). The @rhombus(elementwise) flag
  (@tt{elementwise} in textual IR) makes an operation on a
  vector atomic only for each element. The
  @rhombus(ordering) cannot be @rhombus(#'not_atomic) or
  @rhombus(#'unordered); encoding fails with an error
  otherwise.
}

@doc(
  class llvm.Gep(
    source_type :: llvm.Type,
    base :: llvm.Value,
    indices :: List.of(llvm.Value) = [],
    ~flags: flags :: Set.of(llvm.GepFlag) = Set{},
  ):
    extends llvm.Instruction
){
  An address computation (@tt{getelementptr}) from the
  @rhombus(base) pointer, by the @rhombus(indices) into the
  @rhombus(source_type). The result is a pointer in the
  address space of the @rhombus(base), or a vector of such
  pointers if the @rhombus(base) or any index is a vector.

  The @rhombus(indices) must be integers (or vectors of
  them), and those after the first must lead to an element
  of the @rhombus(source_type), where an index into a struct
  must be a constant @tt{i32} (or a vector of equal ones)
  that is less than the number of its elements; encoding
  fails with an error otherwise.
}

@//=============================================================================
@subsection(~tag: "llvm-calls"){Calls and Exceptions}

@doc(
  class llvm.Call(
    type :: llvm.FunctionType,
    callee :: llvm.Value,
    args :: List.of(llvm.Value) = [],
    ~cc: cc :: llvm.CallingConv = #'ccc,
    ~attributes: attributes :: llvm.AttributeList = llvm.AttributeList(),
    ~tail: tail :: llvm.TailKind = #'none,
    ~fast_math: fast_math :: Set.of(llvm.FastMathFlag) = Set{},
    ~bundles: bundles :: List.of(llvm.OperandBundle) = [],
  ):
    extends llvm.Instruction
  enum llvm.TailKind
  | none
  | tail
  | musttail
  | notail
){
  A call of the @rhombus(callee), which must be a pointer
  (or an @rhombus(llvm.InlineAsm, ~class)), as a function of
  the @rhombus(type), with the @rhombus(args); the result
  has the @rhombus(type)'s result type. There must be
  exactly one argument for each parameter of the
  @rhombus(type), or at least as many arguments as
  parameters if the @rhombus(type) is variadic; each
  argument must be of the corresponding parameter's type,
  and an argument for a parameter of type
  @rhombus(#'metadata) must be an
  @rhombus(llvm.MetadataValue, ~class). The @rhombus(cc) is
  the calling convention, the @rhombus(attributes) are those
  of the call site, and the @rhombus(tail) is the call's
  tail-call marker (if any). The @rhombus(fast_math) flags
  are allowed only for a floating-point result type, as
  described for @rhombus(llvm.Select, ~class).

  A variadic argument can be an
  @rhombus(llvm.MetadataValue, ~class), which LLVM writes as
  if it were a value (by the metadata's ID, relative to the
  call's value ID) followed by its type; its reader takes
  such a ``forward reference'' of type @tt{metadata} to be
  metadata, but reads an ID below the call's value ID as a
  value instead, which LLVM's own writer does not avoid.
  Decoding handles such an argument in the same way as
  LLVM, and so does encoding, except that it fails with an
  error for an argument whose metadata ID would be below the
  call's value ID. More specifically, encoding numbers
  metadata strings, then constants used as metadata, then
  nodes, and then the function's @tech{function-local
  metadata}; and values as global values, then the module's
  constants, then the function's parameters, its own
  constants, and the results of its instructions.
  @margin_note{This appears to be a bug in LLVM's writer;
  until it is fixed, metadata as a variadic argument is best
  avoided.}
}

@doc(
  class llvm.OperandBundle(
    tag :: Bytes || ReadableString,
    inputs :: List.of(llvm.Value) = [])
){
  An operand bundle of a call, invoke, or callbr (as in
  @tt{[ "deopt"(i32 1) ]}), whose inputs can include
  @rhombus(llvm.MetadataValue, ~class)s. A call or invoke
  within a funclet (see @secref("llvm-funclets")) has a
  @rhombus(#"funclet") bundle, whose input is the funclet's
  pad.
}

@doc(
  class llvm.VaArg(type :: llvm.Type, list :: llvm.Value):
    extends llvm.Instruction
){
  A retrieval of the next variadic argument, of the
  @rhombus(type), from the @tt{va_list} at the
  @rhombus(list).
}

@doc(
  class llvm.LandingPad(
    type :: llvm.Type,
    clauses :: List.of(llvm.CatchClause || llvm.FilterClause) = [],
    ~cleanup: cleanup :: Boolean = #false,
  ):
    extends llvm.Instruction
  class llvm.CatchClause(value :: llvm.Value)
  class llvm.FilterClause(value :: llvm.Value)
){
  The landing pad at the start of a block to which an
  @rhombus(llvm.Invoke, ~class) unwinds, which produces a
  value of the @rhombus(type) that describes the exception.
  The @rhombus(clauses) correspond to @tt{catch} and
  @tt{filter} clauses in textual IR, and @rhombus(cleanup)
  to the @tt{cleanup} keyword.
}

@//=============================================================================
@subsection(~tag: "llvm-funclets"){Funclet-Based Exception Handling}

The instructions in this section implement exception
handling with @deftech{funclets}, as on Windows (with the
personalities @tt{__CxxFrameHandler3} and
@tt{__C_specific_handler}, for example), in contrast to the
@rhombus(llvm.LandingPad, ~class)s of other platforms: each
handler and cleanup is a region of a function that starts
with a pad (an @rhombus(llvm.CatchPad, ~class) or an
@rhombus(llvm.CleanupPad, ~class)), which the personality
may run as a function of its own. A pad produces a value of
type @rhombus(#'token), which instructions in the funclet
refer to: the @rhombus(llvm.CatchRet, ~class) or
@rhombus(llvm.CleanupRet, ~class) that leaves it, a nested
pad or @rhombus(llvm.CatchSwitch, ~class) (as its
@rhombus(parent)), and the @rhombus(#"funclet") operand
bundles of calls and invokes within it.

The @rhombus(parent) of an instruction that is not within a
funclet is @tt{none}; that is,
@rhombus(llvm.NullConstant(#'token)). An @rhombus(unwind)
of @rhombus(#false) corresponds to @tt{unwind to caller}.
Encoding fails with an error if a @rhombus(parent) or
@rhombus(pad) is not of type @rhombus(#'token); LLVM's
verifier checks the rest (that each refers to the right
kind of instruction, for instance).

@doc(
  class llvm.CatchSwitch(
    parent :: llvm.Value,
    handlers :: List.of(llvm.LocalName),
    ~unwind: unwind :: maybe(llvm.LocalName) = #false,
  ):
    extends llvm.Instruction
){
  A terminator that dispatches an exception to one of the
  @rhombus(handlers) (each a block that starts with an
  @rhombus(llvm.CatchPad, ~class)), or else unwinds to the
  block named @rhombus(unwind) (or to the caller), which
  produces a @rhombus(#'token) for the handlers' pads to
  refer to. This corresponds to @tt{catchswitch within
  @italic{parent} [label @italic{handler}, ...] unwind
  @italic{...}} in textual IR.
}

@doc(
  class llvm.CatchPad(parent :: llvm.Value, args :: List.of(llvm.Value) = []):
    extends llvm.Instruction
  class llvm.CleanupPad(parent :: llvm.Value, args :: List.of(llvm.Value) = []):
    extends llvm.Instruction
){
  The pads at the start of a handler's funclet and of a
  cleanup's funclet, respectively, each of which produces a
  @rhombus(#'token). The @rhombus(parent) of an
  @rhombus(llvm.CatchPad, ~class) is its
  @rhombus(llvm.CatchSwitch, ~class), and that of an
  @rhombus(llvm.CleanupPad, ~class) is the enclosing pad
  (or @tt{none}); the @rhombus(args) are for the
  personality, which interprets them (e.g., as a type
  descriptor, flags, and the address of the exception
  object's variable, for @tt{__CxxFrameHandler3}).
}

@doc(
  class llvm.CatchRet(pad :: llvm.Value, dest :: llvm.LocalName):
    extends llvm.Instruction
  class llvm.CleanupRet(
    pad :: llvm.Value,
    ~unwind: unwind :: maybe(llvm.LocalName) = #false,
  ):
    extends llvm.Instruction
){
  Terminators that leave the funclet of an
  @rhombus(llvm.CatchPad, ~class) (its @rhombus(pad)) for
  the block named @rhombus(dest), which ends the handling of
  the exception (@tt{catchret from @italic{pad} to label
  @italic{dest}}); and that leave the funclet of an
  @rhombus(llvm.CleanupPad, ~class), which continues the
  exception's propagation by unwinding to the block named
  @rhombus(unwind) (or to the caller), respectively.
}

@//=============================================================================
@subsection(~tag: "llvm-aggregates"){Aggregates and Vectors}

@doc(
  class llvm.ExtractValue(agg :: llvm.Value, indices :: List.of(Nat)):
    extends llvm.Instruction
  class llvm.InsertValue(
    agg :: llvm.Value,
    value :: llvm.Value,
    indices :: List.of(Nat),
  ):
    extends llvm.Instruction
){
  An extraction of the element of the struct or array
  @rhombus(agg) at the path @rhombus(indices), and a copy of
  @rhombus(agg) in which that element is replaced by the
  @rhombus(value), respectively. The @rhombus(indices) must
  be nonempty and valid for the type of @rhombus(agg) (where
  no element along the path can be a vector), and the
  @rhombus(value) must have the type of the element;
  encoding fails with an error otherwise.
}

@doc(
  class llvm.ExtractElement(vec :: llvm.Value, index :: llvm.Value):
    extends llvm.Instruction
  class llvm.InsertElement(
    vec :: llvm.Value,
    value :: llvm.Value,
    index :: llvm.Value,
  ):
    extends llvm.Instruction
){
  An extraction of the element of the vector @rhombus(vec)
  at the @rhombus(index), and a copy of @rhombus(vec) in
  which that element is replaced by the @rhombus(value)
  (which must be of the vector's element type),
  respectively. The @rhombus(index) must be an integer.
}

@doc(
  class llvm.ShuffleVector(
    v1 :: llvm.Value,
    v2 :: llvm.Value,
    mask :: List.of(maybe(Nat)),
  ):
    extends llvm.Instruction
){
  A vector of the elements of the vectors @rhombus(v1) and
  @rhombus(v2) (which must be of the same type) chosen by
  the @rhombus(mask), whose elements are indices into their
  concatenation, or @rhombus(#false) for @tt{poison}. The
  result has the element type of @rhombus(v1), the length of
  the @rhombus(mask), and is scalable iff @rhombus(v1) is.

  The @rhombus(mask) must be nonempty, and its elements less
  than 2@superscript{31}; moreover, if @rhombus(v1) is
  scalable, its elements must be all @rhombus(0) or all
  @rhombus(#false), since only those masks can be written
  for scalable vectors. Encoding fails with an error
  otherwise. (Decoding fails with an error for a mask that
  is a splat of more than 2@superscript{20} elements.)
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
  A binary operation of an @rhombus(llvm.Binary, ~class) or
  @rhombus(llvm.BinaryConstant, ~class), where the last five
  are the floating-point operations, and its flags.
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
  A cast operation of an @rhombus(llvm.Cast, ~class) or
  @rhombus(llvm.CastConstant, ~class), and its flags.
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
  A flag of an @rhombus(llvm.Gep, ~class) or
  @rhombus(llvm.GepConstant, ~class). LLVM considers
  @rhombus(#'inbounds) to imply @rhombus(#'nusw), so a set
  of flags in @tech{normal form} does not have both.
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
  The predicate of an @rhombus(llvm.ICmp, ~class) or
  @rhombus(llvm.FCmp, ~class), respectively.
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
  The operation of an @rhombus(llvm.AtomicRmw, ~class).
}

@//=============================================================================
@section(~tag: "llvm-debug"){Function-Local Metadata and Debug Information}

Besides the metadata nodes of
@rhombus(llvm.Module.metadata), a function can use metadata
that is particular to it, and its instructions can have
debug locations and debug records (the form of debug
information about variables that LLVM uses instead of calls
to intrinsics such as @tt{llvm.dbg.value}). Debug locations
and records refer to the nodes of debug information (such
as a @tt{DILocalVariable}) by their
@tech(~key: "metadata index"){metadata indices}, like other
metadata; this library does not check that the node at such
an index is of the right kind, but LLVM's verifier does.

@doc(
  annot.macro 'llvm.MDOperand'
  class llvm.DIArgList(args :: List.of(llvm.Constant || llvm.LocalRef) = [])
){
  Metadata as an operand, as in an
  @rhombus(llvm.MetadataValue, ~class) or a @tech{debug
  record}; and a list of values as metadata
  (@tt{!DIArgList(...)}), which serves as the location of a
  debug record whose variable is computed from several
  values. Such an operand is a byte string, the @tech{metadata
  index} of a node, a @tech{constant} (as metadata), or
  @deftech{function-local metadata}, which is an
  @rhombus(llvm.LocalRef, ~class) (a local as metadata, as
  in @tt{metadata i32 %x}) or an
  @rhombus(llvm.DIArgList, ~class); the
  @rhombus(llvm.MDOperand, ~annot) annotation is satisfied
  by any of those.

  Function-local metadata is not a node, so it can be
  neither an element of an @rhombus(llvm.MDNode, ~class) nor
  referred to by a metadata index; instead, it is
  represented where it is used, and equal function-local
  metadata is the same metadata (as LLVM merges it). A local
  as metadata can refer to the result of a later
  instruction, as LLVM allows. Encoding writes a function's
  function-local metadata into that function's own metadata
  block, and fails with an error if it refers to a local
  that the function does not define.
}

@doc(
  class llvm.DebugLoc(
    line :: Int.in(0, 0xFFFFFFFF),
    column :: Int.in(0, 0xFFFF),
    scope :: Nat,
    ~inlined_at: inlined_at :: maybe(Nat) = #false,
    ~implicit_code: implicit_code :: Boolean = #false,
    ~atom_group: atom_group :: Int.in(0, 0x1FFFFFFFFFFFFFFF) = 0,
    ~atom_rank: atom_rank :: Int.in(0, 7) = 0,
  )
){
  The debug location of an instruction (as in @tt{!dbg
  !DILocation(...)}), whose fields correspond to those of a
  @tt{DILocation} (@tt{line}, @tt{column}, @tt{scope},
  @tt{inlinedAt}, @tt{isImplicitCode}, @tt{atomGroup}, and
  @tt{atomRank}, respectively), and are limited to the sizes
  in which LLVM keeps them. The @rhombus(scope) and
  @rhombus(inlined_at) are
  @tech(~key: "metadata index"){metadata indices} (of a
  @tt{DILocalScope} and a @tt{DILocation}, respectively, in
  valid IR).

  Bitcode writes the location of an instruction as the
  fields of a record that follows the instruction, rather
  than as a node, and LLVM's reader makes a uniqued
  @tt{DILocation} of them; the location is therefore not a
  @tech{metadata index}, and whether it was a distinct
  @tt{DILocation} is not preserved (even by LLVM). LLVM's
  writer writes a location that is equal to the last one
  that it wrote in the same function more compactly, and so
  does encoding.
}

@doc(
  interface llvm.DebugRecord
  class llvm.DbgValue(
    value :: llvm.MDOperand,
    variable :: Nat,
    expression :: Nat,
    location :: Nat,
  ):
    implements llvm.DebugRecord
  class llvm.DbgDeclare(
    value :: llvm.MDOperand,
    variable :: Nat,
    expression :: Nat,
    location :: Nat,
  ):
    implements llvm.DebugRecord
  class llvm.DbgDeclareValue(
    value :: llvm.MDOperand,
    variable :: Nat,
    expression :: Nat,
    location :: Nat,
  ):
    implements llvm.DebugRecord
  class llvm.DbgAssign(
    value :: llvm.MDOperand,
    variable :: Nat,
    expression :: Nat,
    assign_id :: Nat,
    address :: llvm.MDOperand,
    address_expression :: Nat,
    location :: Nat,
  ):
    implements llvm.DebugRecord
  class llvm.DbgLabel(label :: Nat, location :: Nat):
    implements llvm.DebugRecord
){
  A @deftech{debug record}, which describes a source
  variable or label at the point of the instruction that it
  precedes, and is part of that instruction (see
  @rhombus(llvm.Instruction.debug_records)). The classes
  correspond to @tt{#dbg_value}, @tt{#dbg_declare},
  @tt{#dbg_declare_value}, @tt{#dbg_assign}, and
  @tt{#dbg_label} in textual IR, respectively, with their
  operands in the same order. The @rhombus(value) and
  @rhombus(address) are metadata operands (typically a
  local, a @tech{constant}, or an
  @rhombus(llvm.DIArgList, ~class)), and the other fields
  are @tech(~key: "metadata index"){metadata indices}: of a
  @tt{DILocalVariable}, @tt{DIExpression}s, a
  @tt{DIAssignID}, a @tt{DILabel}, and a @tt{DILocation} in
  valid IR.

  LLVM's writer writes the @rhombus(value) of an
  @rhombus(llvm.DbgValue, ~class) that is a constant or a
  local (other than the result of a later instruction) more
  compactly, by its value ID, and so does encoding. Since
  bitcode writes a debug record after the instruction that
  it precedes, the result of that instruction is not a
  later one in this sense.
}

@//=============================================================================
@section(~tag: "llvm-builders"){Builders}

A @deftech{function builder} and a @deftech{module builder}
construct an @rhombus(llvm.Function, ~class) and an
@rhombus(llvm.Module, ~class), respectively, a piece at a
time, as a compiler typically generates them; each is a
mutable object whose @rhombus(build) method constructs the
immutable counterpart of what has been added to it so far
(and which can therefore be called again after more is
added). Beyond collecting the pieces, the builders take
care of the bookkeeping that constructing the model directly
would leave to a program: a function builder chooses unique
names for @tech{locals}, keeps an insertion point among its
blocks, completes phis after the fact, attaches debug
information to the instructions that it inserts, and infers
the types of values; a module builder turns declarations
into definitions, chooses unique names for global values on
request, and assigns
@tech(~key: "metadata index"){metadata indices}, sharing one
among equal uniqued nodes.

Other than resolving or reporting conflicts between names,
the builders check no more than the model's constructors do;
that is, they accept whatever the model can represent, and
leave it to encoding (or to LLVM's verifier) to report what
is invalid, as described for
@rhombus(llvm.Module.to_bytes).

@examples(
  ~eval: llvm_eval
  ~defn:
    // Defines `sum`, which adds up the numbers below a
    // positive `n`.
    fun define_sum(mb :: llvm.ModuleBuilder):
      def fb:
        mb.define(
          "sum", llvm.FunctionType(llvm.i32, [llvm.i32]),
          ~param_names: ["n"])
      def [n] = fb.params
      def entry = fb.block("entry")
      def loop = fb.block("loop")
      def exit = fb.block("exit")
      def zero = llvm.IntConstant(llvm.i32, 0)
      fb.position_at_end(entry)
      fb.emit(llvm.Br(loop))
      fb.position_at_end(loop)
      def i:
        fb.emit(llvm.Phi(llvm.i32, [llvm.PhiIncoming(zero, entry)], ~name: "i"))
      def acc:
        fb.emit(llvm.Phi(llvm.i32, [llvm.PhiIncoming(zero, entry)], ~name: "acc"))
      def acc_next = fb.emit(llvm.Binary(#'add, acc, i, ~name: "acc"))
      def i_next:
        fb.emit(llvm.Binary(#'add, i, llvm.IntConstant(llvm.i32, 1), ~name: "i"))
      fb.add_incoming(i, i_next, loop)
      fb.add_incoming(acc, acc_next, loop)
      def done = fb.emit(llvm.ICmp(#'eq, i_next, n))
      fb.emit(llvm.CondBr(done, exit, loop))
      fb.position_at_end(exit)
      fb.emit(llvm.Ret(acc_next))
      fb
  ~repl:
    def mb = llvm.ModuleBuilder(~triple: "aarch64-unknown-linux-gnu")
    def fb = define_sum(mb)
    def mod = mb.build()
    for List (inst in mod.functions[0].blocks[1].instructions):
      inst.name
    fb.type_of(llvm.LocalRef(0))
    llvm.Module.from_bytes(mod.to_bytes()) == mod
)

@//=============================================================================
@subsection(~tag: "llvm-function-builders"){Function Builders}

@doc(
  class llvm.FunctionBuilder():
    constructor (
      name :: llvm.GlobalName,
      type :: llvm.FunctionType,
      ~param_names: param_names :: maybe(List.of(maybe(Bytes || ReadableString))) = #false,
      ~& options :: Map)
  property (fb :: llvm.FunctionBuilder).name :: ImmutableBytes || Nat
  property (fb :: llvm.FunctionBuilder).type :: llvm.FunctionType
  property (fb :: llvm.FunctionBuilder).params :: List.of(llvm.LocalRef)
  property (fb :: llvm.FunctionBuilder).ref :: llvm.GlobalRef
){
  A @tech{function builder} for a function of the given
  @rhombus(name) and @rhombus(type), which starts with no
  blocks and no insertion point. The @rhombus(options) are
  keyword arguments for the constructor of
  @rhombus(llvm.Function, ~class), other than
  @rhombus(~param_names) and @rhombus(~blocks), that give
  the function's other properties (such as its
  @rhombus(~linkage) and @rhombus(~attributes)); the
  constructor checks them by constructing a declaration with
  them, and so fails with that constructor's error if any of
  them is not valid.

  The @rhombus(param_names) name the parameters, where
  @rhombus(#false) (for the list, or for one of its
  elements) leaves a parameter unnamed; the list must have
  exactly one element for each parameter of the
  @rhombus(type), and the constructor fails with an error
  otherwise. The @rhombus(llvm.FunctionBuilder.params)
  property gives a reference to each parameter, by the name
  that it actually gets (see below), and the
  @rhombus(llvm.FunctionBuilder.ref) property a reference to
  the function itself.

  Each of the function's @tech{locals} (its parameters,
  blocks, and the results of instructions) gets a name that
  no other local of the function has: a requested name is
  used as it is if it is free, and otherwise with a number
  appended (e.g., @rhombus(#"x1") for @rhombus("x")), where
  the numbers come from a counter that the whole function
  shares, as LLVM makes the names of locals unique; and a
  local without a requested name (or with an empty one, or a
  number) gets the least number that is free and greater
  than the previous such number, which makes it unnamed in
  the sense of @secref("llvm-names"). Unnamed locals are
  therefore numbered in the order in which they are created,
  rather than in the order in which decoding numbers them,
  so a function built with unnamed locals is in
  @tech{normal form} only if they were created in the latter
  order.
}

@doc(
  method (fb :: llvm.FunctionBuilder).update(~& options :: Map) :: Void
){
  Changes the function's properties, as given to the
  constructor of @rhombus(llvm.FunctionBuilder, ~class), to
  include the @rhombus(options), each of which replaces any
  earlier option with the same keyword; this can be useful
  when a property (such as a @rhombus(~personality)) is
  known only once the body has been generated. The
  @rhombus(options) are checked in the same way as the
  constructor's.
}

@doc(
  method (fb :: llvm.FunctionBuilder).block(
    name :: maybe(Bytes || ReadableString) = #false
  ) :: ImmutableBytes || Nat
  method (fb :: llvm.FunctionBuilder).move_block_to_end(
    block :: llvm.LocalName
  ) :: Void
){
  Adds an empty block to the end of the function and returns
  its name, which is the @rhombus(name) made unique (the
  first form), or moves the @rhombus(block) to the end of
  the function (the second form). The first block added is
  the entry block. Moving a block changes only the order in
  which blocks are listed, which is useful for putting a
  block that is added early (such as the block that a loop
  exits to, which the loop's branches refer to) after the
  blocks that are generated in the meantime.
}

@doc(
  method (fb :: llvm.FunctionBuilder).position_at_end(
    block :: llvm.LocalName
  ) :: Void
  method (fb :: llvm.FunctionBuilder).position_at_start(
    block :: llvm.LocalName
  ) :: Void
  property (fb :: llvm.FunctionBuilder).insertion_block
    :: maybe(ImmutableBytes || Nat)
  method (fb :: llvm.FunctionBuilder).is_terminated(
    block :: maybe(llvm.LocalName) = #false
  ) :: Boolean
){
  Sets the insertion point, at which
  @rhombus(llvm.FunctionBuilder.emit) inserts instructions,
  to the end of the @rhombus(block) (the first form) or to
  its start (the second form). Since each instruction is
  inserted after the one inserted before it at the same
  position, instructions inserted at the start of a block
  stay in the order in which they are inserted, before the
  instructions that the block already had; this suits the
  @rhombus(llvm.Alloca, ~class)s of an entry block, for
  instance, which a compiler may generate after the entry
  block is otherwise complete.

  The @rhombus(llvm.FunctionBuilder.insertion_block)
  property reports the block of the insertion point, or
  @rhombus(#false) if none has been set, and
  @rhombus(llvm.FunctionBuilder.is_terminated) reports
  whether the @rhombus(block) (or else the insertion block)
  ends with a terminator, so that a compiler can avoid
  adding a branch after, e.g., an
  @rhombus(llvm.Ret, ~class).

  Each fails with an error if there is no such block, or
  (for @rhombus(llvm.FunctionBuilder.is_terminated) without
  a @rhombus(block)) no insertion point.
}

@doc(
  method (fb :: llvm.FunctionBuilder).emit(inst :: llvm.Instruction)
    :: maybe(llvm.LocalRef)
){
  Inserts @rhombus(inst) at the insertion point, and returns
  a reference to its result, or @rhombus(#false) if it has
  none (i.e., if it is an @rhombus(llvm.Store, ~class), an
  @rhombus(llvm.Fence, ~class), a terminator other than an
  @rhombus(llvm.Invoke, ~class) or
  @rhombus(llvm.CallBr, ~class), or a call of a function
  whose result type is @rhombus(#'void)).

  The inserted instruction is @rhombus(inst) with three of
  its fields replaced (using @rhombus(with)):
  @itemlist(
    @item{its @rhombus(name) is made unique, as described
    for @rhombus(llvm.FunctionBuilder, ~class), so that the
    name of @rhombus(inst) is only a request, and the
    returned reference has the name that the instruction
    actually gets;},

    @item{if it has no @rhombus(debug_loc), it gets the
    builder's @rhombus(llvm.FunctionBuilder.debug_loc);
    and},

    @item{the debug records added with
    @rhombus(llvm.FunctionBuilder.add_debug_record) since
    the previous instruction was inserted precede its own
    @rhombus(debug_records).})

  Inserting fails with an error if there is no insertion
  point, or if @rhombus(inst) has a name but no result.
  Nothing else about @rhombus(inst) is checked; in
  particular, an instruction can be inserted after a
  terminator, and its operands can refer to locals that do
  not exist (yet), although encoding the built function
  fails with an error if either is still the case.
}

@doc(
  property (fb :: llvm.FunctionBuilder).debug_loc
    :: maybe(llvm.DebugLoc)
  property (fb :: llvm.FunctionBuilder).debug_loc
    := (loc :: maybe(llvm.DebugLoc))
  method (fb :: llvm.FunctionBuilder).add_debug_record(
    rec :: llvm.DebugRecord
  ) :: Void
){
  The @rhombus(llvm.FunctionBuilder.debug_loc) property is
  the builder's current debug location, which (unless it is
  @rhombus(#false), as it is initially) becomes the debug
  location of each instruction that
  @rhombus(llvm.FunctionBuilder.emit) inserts without one of
  its own; assigning it therefore changes the location of
  the instructions inserted afterward, much as
  @tt{SetCurrentDebugLocation} does for LLVM's
  @tt{IRBuilder}.

  The @rhombus(llvm.FunctionBuilder.add_debug_record) method
  adds a @tech{debug record} to precede the next instruction
  that is inserted, wherever that is inserted. Building the
  function fails with an error while there are records that
  no instruction has followed.
}

@doc(
  method (fb :: llvm.FunctionBuilder).add_incoming(
    phi :: llvm.LocalRef,
    value :: llvm.Value,
    block :: llvm.LocalName
  ) :: Void
){
  Adds an incoming @rhombus(value) from the @rhombus(block)
  to the end of the @rhombus(llvm.Phi, ~class) whose result
  @rhombus(phi) refers to, replacing the phi in its block;
  this permits a phi to be inserted before the values that
  flow into it exist, as for a loop's induction variable. It
  fails with an error if @rhombus(phi) is not the result of
  a phi that the builder has inserted.
}

@doc(
  method (fb :: llvm.FunctionBuilder).type_of(v :: llvm.Value)
    :: llvm.Type
){
  Infers the type of @rhombus(v) as encoding does: from the
  type of a parameter, from an instruction and the types of
  its operands, or from a constant, where a reference to a
  global value has the type @tt{ptr} in that value's address
  space.

  The types of references to global values other than the
  function itself are known only once the builder belongs to
  a @tech{module builder} (see
  @rhombus(llvm.ModuleBuilder.add_function)), and only for
  the global values that the module builder has; similarly,
  the identified structs that a result's type can depend on
  (as for an @rhombus(llvm.ExtractValue, ~class)) are those
  of that module builder, and there are none otherwise.
  Inference fails with an error if a local or global value
  does not exist (yet), if an instruction's result type
  depends on itself (as it can in unreachable code, unless
  another operand has the same type), or if an operand has a
  type that its instruction does not allow (e.g., a
  non-vector operand of an
  @rhombus(llvm.ExtractElement, ~class)).
}

@doc(
  method (fb :: llvm.FunctionBuilder).build() :: llvm.Function
){
  Constructs the function as it stands: a definition with
  the builder's blocks in order, or a declaration (without
  parameter names) if the builder has no blocks yet. The
  builder remains usable afterward. Building fails with an
  error if a debug record added with
  @rhombus(llvm.FunctionBuilder.add_debug_record) has not
  been followed by an instruction.
}

@//=============================================================================
@subsection(~tag: "llvm-module-builders"){Module Builders}

@doc(
  class llvm.ModuleBuilder():
    constructor (
      ~source_filename: source_filename :: Bytes || ReadableString = #"",
      ~triple: triple :: String = "",
      ~datalayout: datalayout :: String = "")
  property (mb :: llvm.ModuleBuilder).source_filename :: ImmutableBytes
  property (mb :: llvm.ModuleBuilder).source_filename
    := (name :: Bytes || ReadableString)
  property (mb :: llvm.ModuleBuilder).triple :: String
  property (mb :: llvm.ModuleBuilder).triple := (triple :: String)
  property (mb :: llvm.ModuleBuilder).datalayout :: String
  property (mb :: llvm.ModuleBuilder).datalayout := (layout :: String)
  method (mb :: llvm.ModuleBuilder).build() :: llvm.Module
){
  A @tech{module builder}, which starts with the given
  source file name, target triple, and data layout (each of
  which is also an assignable property), and is otherwise
  empty.

  The @rhombus(llvm.ModuleBuilder.build) method constructs
  the module as it stands, with the global values of each
  kind, the identified structs, the comdats, and the named
  metadata each in the order in which they were first added,
  and with each @tech{function builder} that was added built
  by its own @rhombus(llvm.FunctionBuilder.build) method.
  The builder remains usable afterward. Building fails with
  an error if a @tech{metadata index} reserved by
  @rhombus(llvm.ModuleBuilder.reserve_metadata) has not been
  set, or if a function builder cannot be built.
}

@doc(
  method (mb :: llvm.ModuleBuilder).add_global(
    gv :: llvm.GlobalVariable
  ) :: llvm.GlobalRef
  method (mb :: llvm.ModuleBuilder).add_function(
    f :: llvm.Function || llvm.FunctionBuilder
  ) :: llvm.GlobalRef
  method (mb :: llvm.ModuleBuilder).add_alias(a :: llvm.Alias)
    :: llvm.GlobalRef
  method (mb :: llvm.ModuleBuilder).add_ifunc(i :: llvm.IFunc)
    :: llvm.GlobalRef
){
  Adds a global variable, function, alias, or ifunc to the
  module, and returns a reference to it by name. A
  @tech{function builder} that is added is built along with
  the module, and can refer to the module's global values
  and identified structs from then on (see
  @rhombus(llvm.FunctionBuilder.type_of)); it can be added
  to only one module builder, and only once.

  Like LLVM's @tt{getOrInsertFunction}, adding a value under
  a name that is taken is not necessarily an error; instead,
  a declaration and a definition of the same global variable
  (or function) are merged. More specifically, when the name
  belongs to a global variable (or function) of the same
  type and address space as the new one:
  @itemlist(
    @item{if the new value is equal to the existing one, or
    is a declaration (i.e., a global variable without an
    initializer, or a function without blocks), the existing
    value is kept, and the new one is ignored;},

    @item{otherwise, if the existing value is a declaration,
    the new value replaces it, taking its position among the
    module's values; and},

    @item{otherwise, both are definitions, and adding fails
    with an error.})

  A function builder counts as a definition, even while it
  has no blocks. An alias or ifunc, which is always a
  definition, is ignored if it is equal to the one that has
  its name, and adding fails with an error otherwise.
  Adding also fails with an error if the name belongs to a
  value of another kind, or to a global variable (or
  function) of a different type or address space.
}

@doc(
  method (mb :: llvm.ModuleBuilder).define(
    name :: llvm.GlobalName,
    type :: llvm.FunctionType,
    ~param_names: param_names :: maybe(List.of(maybe(Bytes || ReadableString))) = #false,
    ~& options :: Map
  ) :: llvm.FunctionBuilder
){
  Makes a @tech{function builder} from the arguments, as the
  constructor of @rhombus(llvm.FunctionBuilder, ~class)
  does, adds it to the module with
  @rhombus(llvm.ModuleBuilder.add_function), and returns it.
  If the module has a declaration of a function with the
  same @rhombus(name) and @rhombus(type), the declaration's
  properties are the defaults for the @rhombus(options);
  that is, the definition takes the declaration's place
  @italic{and} its properties, except where the
  @rhombus(options) override them.
}

@doc(
  method (mb :: llvm.ModuleBuilder).fresh_name(
    base :: maybe(Bytes || ReadableString) = #false
  ) :: ImmutableBytes || Nat
){
  Returns a name that no global value of the module has, and
  reserves it for a value that is added later: the
  @rhombus(base) if that is free, and otherwise the
  @rhombus(base) followed by a period and a number (e.g.,
  @rhombus(#"str.1") for @rhombus("str")), as LLVM makes the
  names of global values unique; or, if the @rhombus(base)
  is @rhombus(#false) or empty, a number, for an unnamed
  value. A reserved name that no value is added under does
  not appear in the built module.

  Unlike the names of @tech{locals}, the names of global
  values are significant beyond the module (to a linker,
  for instance), so a module builder makes them unique only
  on request; adding a value under a name that is taken is
  handled as described for
  @rhombus(llvm.ModuleBuilder.add_global).
}

@doc(
  method (mb :: llvm.ModuleBuilder).global_string(
    bstr :: Bytes || ReadableString,
    ~name: name :: maybe(Bytes || ReadableString) = #false,
    ~nul_terminated: nul_terminated :: Boolean = #true,
    ~addrspace: addrspace :: Int.in(0, 0xFFFFFF) = 0
  ) :: llvm.GlobalRef
){
  Adds a global variable that holds the bytes of
  @rhombus(bstr), followed by a 0 byte if
  @rhombus(nul_terminated), as an
  @rhombus(llvm.StringConstant, ~class) of type
  @tt{[@italic{n} x i8]}, and returns a reference to it.
  Like the strings that LLVM's
  @tt{IRBuilder::CreateGlobalString} makes, the variable is
  private, constant, and @tt{unnamed_addr}, with an
  alignment of 1.

  Without a @rhombus(name), the variable is unnamed, and it
  is shared by every call with the same contents and address
  space. With a @rhombus(name), the variable is named by
  @rhombus(llvm.ModuleBuilder.fresh_name) after it (so that,
  e.g., all of a module's strings can be named after
  @rhombus(".str"), as by clang), and is not shared.
}

@doc(
  method (mb :: llvm.ModuleBuilder).add_struct(
    s :: llvm.NamedStruct
  ) :: llvm.NamedType
  method (mb :: llvm.ModuleBuilder).add_comdat(c :: llvm.Comdat)
    :: Void
){
  Adds an identified struct, returning a reference to it by
  name (the first form), or a comdat (the second form).
  Adding a struct (or comdat) that is equal to one already
  added has no effect. Moreover, an opaque struct (i.e., one
  whose @rhombus(body) is @rhombus(#false)) acts like a
  declaration: it can be added before its body is known, and
  then completed by adding the struct with its body, which
  replaces it; and adding an opaque struct under a name that
  is already defined has no effect. (A struct that refers to
  itself, however, needs no such declaration, since an
  @rhombus(llvm.NamedType, ~class) refers to a struct by
  name.)

  Adding fails with an error if the name belongs to a struct
  with a different body, or to a comdat with a different
  selection kind.
}

@doc(
  method (mb :: llvm.ModuleBuilder).add_asm(
    text :: Bytes || ReadableString,
    ~target_cpu: target_cpu :: String = "",
    ~target_features: target_features :: String = ""
  ) :: Void
){
  Appends @rhombus(text) to the module's inline assembly,
  adding a newline if it does not end with one, as LLVM's
  @tt{Module::appendModuleInlineAsm} does. The
  @rhombus(text) is appended to the last
  @rhombus(llvm.AsmFragment, ~class) if that has the same
  target CPU and features, and starts a new fragment
  otherwise; empty @rhombus(text) is ignored. The module's
  assembly is therefore always in the form that decoding
  gives (see @secref("llvm-normalization")).
}

@doc(
  method (mb :: llvm.ModuleBuilder).add_metadata(
    node :: llvm.AnyMDNode
  ) :: Nat
  method (mb :: llvm.ModuleBuilder).reserve_metadata() :: Nat
  method (mb :: llvm.ModuleBuilder).set_metadata(
    index :: Nat,
    node :: llvm.AnyMDNode
  ) :: Void
){
  Adds a metadata node to the end of the module's
  @rhombus(llvm.Module.metadata) and returns its
  @tech{metadata index} (the first form), unless the node is
  uniqued and equal (by @rhombus(==)) to a uniqued node
  already added, in which case it returns that node's index
  instead; since LLVM merges equal uniqued nodes, encoding
  would reject a module with two of them (see
  @rhombus(llvm.MDNode, ~class)). A distinct node is always
  added. LLVM's broader notion of equality for ODR members
  (see @secref("llvm-debug-info")) is not taken into
  account, however, so two such members can still be added.

  Since nodes refer to each other by index, a node in a
  cycle (such as the distinct node of a loop's
  @tt{llvm.loop} metadata, which refers to itself) needs its
  index before it can be constructed;
  @rhombus(llvm.ModuleBuilder.reserve_metadata) therefore
  reserves the next index for a node (the second form), and
  @rhombus(llvm.ModuleBuilder.set_metadata) sets the node at
  a reserved index (the third form), which it can do only
  once for each index. Setting fails with an error if the
  @rhombus(index) is not reserved or is already set, or if
  the @rhombus(node) is uniqued and equal to another
  uniqued node.
}

@doc(
  method (mb :: llvm.ModuleBuilder).add_named_metadata(
    name :: Bytes || ReadableString,
    index :: Nat, ...
  ) :: Void
){
  Appends each @rhombus(index) (a
  @tech{metadata index}) to the nodes of the named metadata
  of the given @rhombus(name), which is added to the module
  (after the named metadata already added) if the module
  does not have it yet. Named metadata that accumulates
  nodes (such as @tt{llvm.module.flags} or
  @tt{llvm.dbg.cu}) can therefore be extended by each part
  of a compiler that needs to.
}

@doc(
  method (mb :: llvm.ModuleBuilder).type_of(c :: llvm.Constant)
    :: llvm.Type
){
  Infers the type of a @tech{constant}, as
  @rhombus(llvm.FunctionBuilder.type_of) does; a reference
  to a global value must refer to one that the module has.
}

@//=============================================================================
@section(~tag: "llvm-text"){Textual IR}

A module can be printed as textual IR (that is, as the
contents of an @filepath{.ll} file), in the syntax that
LLVM 23's parser (as in @tt{llvm-as} or @tt{opt}) reads;
so can each of the objects that make up a module, such as a
type, a constant, an instruction, or a metadata node. The
text of a module is meant to be read by LLVM as well as by
people, but it is @italic{not} meant to match what
@tt{llvm-dis} prints, from which it differs in several
ways:
@itemlist(
  @item{Unnamed values are renumbered, since textual IR
  requires them to be numbered consecutively in the order
  in which they are defined (as @secref("llvm-names")
  describes for decoding), whereas the model requires only
  that their numbers be distinct; an unnamed value's number
  in the text may therefore differ from its name in the
  model. An instruction with a result but no name is
  numbered, too, and unnamed identified structs are
  numbered in the order of @rhombus(llvm.Module.structs).
  Metadata nodes, however, keep their
  @tech(~key: "metadata index"){metadata indices}, which
  need only be distinct.},

  @item{The function attributes of global variables,
  functions, and calls are written as attribute groups
  (such as @tt{#0}), numbered in the order in which they
  are first used, when a whole module is printed, and
  inline otherwise.},

  @item{A debug location is written inline (as
  @tt{!dbg !DILocation(...)}), since the model does not
  keep it as a node (see @rhombus(llvm.DebugLoc, ~class)).},

  @item{A floating-point constant is written in decimal if
  its type is @tt{half}, @tt{bfloat}, @tt{float}, or
  @tt{double} and it is finite, and in hexadecimal (such as
  @tt{f0x7FC00000}) otherwise; a name is quoted (with
  escapes) iff it is not an identifier; and the module's
  source file name is written even if it is empty.},

  @item{There are no comments.})

The text of a module assembles to the same module as its
bitcode, up to what textual IR cannot distinguish: the
widths of the integers in debug information (such as the
value of a @rhombus(llvm.DIEnumerator, ~class)), which
LLVM's parser chooses for itself, and the boundaries
between adjacent fragments of module assembly (see
@rhombus(llvm.AsmFragment, ~class)) with the same target
CPU and features, which it merges. In two more cases, the
parser misreads even the text that @tt{llvm-dis} prints: it
drops the pointer-authentication data (see
@rhombus(llvm.DIPtrAuthData, ~class)) of a derived type if
its key is 0, and it takes a positive numerator or
denominator of a @rhombus(llvm.DIFixedPointType, ~class)
with a signed encoding to be negative. (LLVM's parser also
changes a module in the same ways that its bitcode reader
does, such as by upgrading the data layout or the
attributes of intrinsics.)

Otherwise, printing checks a module only as far as it needs
to in order to write it; for instance, an operand's type is
inferred where the text needs it (as for an
@rhombus(llvm.Binary, ~class)'s first operand), but not
compared with what its context requires. The text of a
module that is not valid IR may therefore be rejected by
LLVM's parser (or verifier), just as its bitcode would be;
for instance, a reference to an undefined block that has a
name is printed as it is. In particular, the parser rejects
a debug record whose location is not a @tt{DILocation}, and
a use of the address of an unnamed block in a later function
than the block's own, both of which bitcode can represent.

Printing fails with an error in the following cases, which
are those in which textual IR cannot represent the model,
or the text cannot be determined:
@itemlist(
  @item{an unnamed global value, identified struct, local,
  or block is referred to but undefined, or two of them (in
  the same function, for locals and blocks) have the same
  number;},

  @item{the text needs the type of a local or global value
  that is undefined, or of a local whose type depends on
  itself (other than as an operand, in unreachable code, of
  the @rhombus(llvm.Binary, ~class),
  @rhombus(llvm.ICmp, ~class), @rhombus(llvm.FCmp, ~class),
  or @rhombus(llvm.Select, ~class) that defines the local,
  if another operand has the same type);},

  @item{the name of a global value, identified struct,
  local, or block is empty or contains a NUL byte (which
  LLVM's parser would take to be no name, and the end of
  the name, respectively), or the name of named metadata
  is empty;},

  @item{an attribute has an unknown kind or an invalid
  encoding, or lacks the type or value that textual IR
  requires (such as a @tt{byval} without a type);},

  @item{an alias's aliasee or an ifunc's resolver is not a
  pointer in the alias's (or ifunc's) address space, since
  textual IR takes the latter from the former; a
  @rhombus(llvm.CallBr, ~class)'s callee is not in the
  program address space (see below), since textual IR
  gives a @tt{callbr} no other; or the mask of a scalable
  @rhombus(llvm.ShuffleVector, ~class) or
  @rhombus(llvm.ShuffleVectorConstant, ~class) is neither
  all zeros nor all poison;},

  @item{a @tech{specialized node} lacks a field that
  textual IR requires, such as the scope of a
  @tt{DILocation} or the file of a @tt{DICompileUnit}, or
  has a number that is too large for it, such as a
  @tt{DW_ATE} encoding above 255; or},

  @item{an object given to @rhombus(llvm.to_text) is not
  part of the model, or needs a context that is not given.})

The program address space of the module's data layout
(@tt{P}) is the default for functions and calls, and address
space 0 is the default for everything else, whatever the
data layout says; @tt{addrspace(}...@tt{)} is written
wherever an address space differs from its default.

A @tech{demangler} (see @secref("disasm-demangling")) can be
given to make the text easier to read. It receives the name
of each global value and comdat that the text mentions
(whether by definition or by reference), exactly as the
model has it, and whatever string it returns is written in
place of the name (after the @litchar{@"@"} or
@litchar{$}) exactly as it is, without quotes or escapes;
it is called at most once for each name each time
something is printed. Text with
demangled names is therefore for people, not for LLVM: a
demangled C++ name (such as @tt{shapes::area(int)}) is not
an identifier. When the demangler returns a non-string,
the name is written as usual, so text printed with a
demangler that returns only non-strings is still valid
IR. Unnamed values, locals, blocks, structs, and metadata
are never demangled.

@doc(
  method (mod :: llvm.Module).to_text(
    ~demangle: demangle :: maybe(Function.of_arity(1)) = #false
  ) :: String
  method (mod :: llvm.Module).write_text(
    out :: Port.Output = Port.Output.current(),
    ~demangle: demangle :: maybe(Function.of_arity(1)) = #false
  ) :: Void
){
  Prints @rhombus(mod) as textual IR, as described above,
  either returning the text or writing it to
  @rhombus(out). The text ends with a newline. The
  @rhombus(demangle) function, if any, is a
  @tech{demangler} for the names of global values and
  comdats.

  @examples(
    ~eval: llvm_eval
    ~defn:
      def adder:
        llvm.Module(
          ~triple: "aarch64-unknown-linux-gnu",
          ~functions: [
            llvm.Function(
              "_Z3addii",
              llvm.FunctionType(llvm.i32, [llvm.i32, llvm.i32]),
              ~param_names: ["a", "b"],
              ~attributes: llvm.AttributeList(~function: {#'nounwind}),
              ~blocks: [
                llvm.Block(
                  "entry",
                  [
                    llvm.Binary(
                      #'add, llvm.LocalRef("a"), llvm.LocalRef("b"),
                      ~name: 5),
                    llvm.Ret(llvm.LocalRef(5))])])])
      fun demangle(name :: ImmutableBytes):
        name == #"_Z3addii" && "add(int, int)"
    ~repl:
      print(adder.to_text())
      print(adder.to_text(~demangle: demangle))
  )
}

@doc(
  fun llvm.to_text(
    v :: Any,
    ~module: mod :: maybe(llvm.Module) = #false,
    ~function: fn :: maybe(llvm.Function) = #false,
    ~demangle: demangle :: maybe(Function.of_arity(1)) = #false
  ) :: String
){
  Prints an object of the model as textual IR, which is
  equivalent to @rhombus(llvm.Module.to_text) for an
  @rhombus(llvm.Module, ~class), and otherwise prints
  @rhombus(v) as it would appear in the text of a module,
  without indentation or a final newline. More
  specifically, @rhombus(v) can be any of the following:
  @itemlist(
    @item{an @rhombus(llvm.Type, ~annot), which is printed
    as a type (such as @tt{ptr addrspace(1)});},

    @item{an @rhombus(llvm.NamedStruct, ~class), an
    @rhombus(llvm.GlobalVariable, ~class), an
    @rhombus(llvm.Function, ~class), an
    @rhombus(llvm.Alias, ~class), an
    @rhombus(llvm.IFunc, ~class), an
    @rhombus(llvm.Comdat, ~class), an
    @rhombus(llvm.AsmFragment, ~class), or an
    @rhombus(llvm.NamedMetadata, ~class), which is printed
    as its definition (or declaration);},

    @item{an @rhombus(llvm.Value, ~annot), which is printed
    with its type, as an operand (such as @tt{i32 7});},

    @item{an @rhombus(llvm.Instruction, ~class) or an
    @rhombus(llvm.DebugRecord, ~annot), which is printed as
    a line of a block, or an @rhombus(llvm.Block, ~class),
    which is printed as its label followed by its
    instructions;},

    @item{an @rhombus(llvm.AnyMDNode, ~annot), which is
    printed as it would follow @tt{!}@italic{N}@tt{ = }, or
    an @rhombus(llvm.DIArgList, ~class) or
    @rhombus(llvm.DebugLoc, ~class), which is printed as it
    would appear inline; or},

    @item{an @rhombus(llvm.Attribute, ~annot), which is
    printed as it would appear inline (such as
    @tt{align 8}).})

  The @rhombus(mod) and @rhombus(fn) are the context in
  which @rhombus(v) is printed. The module determines the
  types (and address spaces) of references to global
  values, the numbers of unnamed global values and structs,
  and the program address space; without one, a global
  value is taken to be in address space 0, unnamed global
  values and structs are printed with the numbers that are
  their names in the model, and address spaces are written
  whenever they are not 0. Similarly, the function
  determines the types of its locals and the numbers of its
  unnamed locals and blocks, which are printed as they
  would be in its definition if @rhombus(v) is one of its
  blocks or instructions (i.e., the same object, by
  @rhombus(===), as one of them). Without a function,
  unnamed locals and blocks are printed with their numbers
  in the model, and printing fails with an error if it
  needs the type of a local (as for an operand). Function
  attributes are always printed inline, there being no
  attribute groups to refer to.

  @examples(
    ~eval: llvm_eval
    ~repl:
      llvm.to_text(llvm.VectorType(4, llvm.i32, ~scalable: #true))
      llvm.to_text(llvm.IntConstant(llvm.i8, -1))
      def add = adder.functions[0]
      llvm.to_text(
        add.blocks[0].instructions[0],
        ~module: adder, ~function: add)
      print(llvm.to_text(add, ~module: adder))
      llvm.to_text(llvm.LocalRef("a"), ~module: adder, ~function: add)
  )
}
