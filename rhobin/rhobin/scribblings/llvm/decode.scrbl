#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/llvm/builder open
      rhobin/llvm/debug_info open
      rhobin/llvm/decode open
      rhobin/llvm/module_visitor open
      rhobin/llvm/operation open
      rhobin/llvm/text open
      rhombus open)

@title(~tag: "llvm-decoding"){Decoding}

@docmodule(~open, rhobin/llvm/decode)

@doc(
  fun decode(
    source :: Bytes || Port.Input,
    visitor :: ModuleVisitor
  )
){
  Decodes a bitcode file, visits its module with the
  @rhombus(visitor), and returns the result of the visitor's
  @rhombus(ModuleVisitor.finish). The file is either
  @rhombus(source) itself or read from it, until an
  end-of-file.

  With a @rhombus(ModuleBuilder, ~class), this copies the
  module; with a @rhombus(TextPrinter, ~class), it prints
  the module. See @secref("llvm-guide-reading") for an
  example with another visitor, and @secref("llvm-order")
  for the order in which things are visited.

  @itemlist(
    @item{@bold{Skipped functions.} If
    @rhombus(ModuleVisitor.define) returns @rhombus(#false),
    as it does by default, the function's body is skipped,
    which costs little. The function's metadata attachments
    are visited even so, and if it has any, so are the
    metadata nodes that only this function uses.},

    @item{@bold{Wrappers and padding.} The file may start
    with the wrapper header that Apple platforms use, and
    may end with padding, of zeros or (as in LLVM) of up to
    8 bytes of anything.})

  Decoding fails with an error if
  @itemlist(
    @item{the input is not well-formed bitcode of a single
    module; for instance, if a record that it needs has the
    wrong number of fields, holds an unknown code, or refers
    to something by an ID that is out of range; or},

    @item{the module uses a feature that this library does
    not support (see @secref("llvm-unsupported")).})

  The @rhombus(visitor) may have visited other parts by the
  time the decoder reaches a malformed one. The builders and
  text printer, however, write nothing before their
  @rhombus(ModuleVisitor.finish) method is called.

  Nothing is dropped silently, other than what the following
  sections describe.
}

@//=============================================================================
@section(~tag: "llvm-normalization"){What Decoding Preserves}

Decoding a module and writing it again, as bitcode or as
text, preserves what the methods of the visitors express,
but @italic{not} the file's layout, nor distinctions that
LLVM does not make either.

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-normalization-skipped"){Skipped Parts}

Decoding skips:
@itemlist(
  @item{the order of the uses of each value, from which
  @tt{llvm-dis} derives the order of each block's
  ``@tt{preds}'' comment;},

  @item{module summaries, as for ThinLTO;},

  @item{the producer string, and the file's symbol tables
  and abbreviations; and},

  @item{constants, metadata kinds, and operand bundle tags
  that nothing uses.})

The order of metadata nodes is not preserved, nor is that of
a global value's metadata attachments of different kinds.

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-normalization-constants"){Constants}

@itemlist(
  @item{@bold{Zeros.} Bitcode has a single form for all zero
  values. Decoding visits the zero of an integer,
  floating-point, or byte type with
  @rhombus(ModuleVisitor.int),
  @rhombus(ModuleVisitor.float), or
  @rhombus(ModuleVisitor.byte), and any other with
  @rhombus(ModuleVisitor.null), including an empty
  aggregate.},

  @item{@bold{Data.} LLVM writes arrays and fixed-length
  vectors as data if their elements are all numbers of the
  types that @rhombus(ModuleVisitor.data) allows, including
  splats of integers and floating-point numbers, such as
  @tt{splat (i32 1)}. It writes arrays of @tt{i8} as
  strings. Decoding visits each as it is written.},

  @item{@bold{Old @tt{inrange}s.} Older versions of LLVM
  wrote the @tt{inrange} of a GEP constant expression as the
  index of an operand, rather than as a range of offsets.
  Decoding drops it, as LLVM's reader does.})

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-normalization-globals"){Types and Global Values}

@itemlist(
  @item{@bold{Unnamed structs.} An identified struct without
  a name (such as @tt{%0 = type { i32 }}) decodes as a
  literal struct.},

  @item{@bold{@tt{dso_local}.} LLVM considers a global value
  to be @tt{dso_local}, whether or not the file says so, if
  it has local linkage (@rhombus(#'internal) or
  @rhombus(#'private)), or a visibility other than
  @rhombus(#'default) and a linkage other than
  @rhombus(#'extern_weak). Decoding gives such a value a
  @rhombus(~dso_local) argument of @rhombus(#true).},

  @item{@bold{Local linkage.} LLVM ignores the visibility
  and DLL storage class of a value with local linkage, so
  decoding gives @rhombus(#'default) for them.},

  @item{@bold{Address spaces.} When a file omits the address
  space of a function or of the result of an @tt{alloca}, as
  older versions of LLVM did, decoding takes it from the
  module's data layout (@tt{P@italic{n}} or
  @tt{A@italic{n}}).},

  @item{@bold{Named codes.} A calling convention, attribute
  kind, or DWARF constant that has a name decodes as a
  symbol, rather than as its number.})

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-normalization-instructions"){Instructions}

@itemlist(
  @item{@bold{GEP flags.} LLVM considers every @tt{inbounds}
  GEP to also be @tt{nusw}, so decoding drops
  @rhombus(#'nusw) from flags that include
  @rhombus(#'inbounds).},

  @item{@bold{Fast-math flags.} The flag that older versions
  of LLVM wrote for ``unsafe algebra'' decodes as all seven
  of the current flags.},

  @item{@bold{Shuffle masks.} A mask element of a
  @tt{shufflevector} that is @tt{undef} decodes as
  @rhombus(#false) (i.e., @tt{poison}).})

@//-----------------------------------------------------------------------------
@subsection(~tag: "llvm-normalization-debug-info"){Debug Information}

@itemlist(
  @item{@bold{Older layouts.} Decoding visits a
  @tech{specialized node} in the current form whatever the
  layout of its record, including the older layouts that
  LLVM fills in with defaults.},

  @item{@bold{Subprograms.} Like LLVM's reader, decoding
  makes a subprogram distinct when it is a definition, and
  moves bit 21 of its DIFlags (the old @tt{main_subprogram}
  flag) into its DISPFlags.},

  @item{@bold{Pointer authentication.} LLVM keeps the
  pointer-authentication data of a derived type in place of
  its alignment, and reads either as the one that the type's
  tag calls for. Decoding therefore gives the data as the
  alignment if the tag is not @rhombus(#'LLVM_ptrauth_type),
  and the alignment as the data if it is. A record that has
  both is an error.},

  @item{@bold{Columns.} LLVM keeps only 16 bits of the
  column of a debug location, and reads a larger column as 0
  (i.e., unknown). Decoding does the same.})

@//=============================================================================
@section(~tag: "llvm-unsupported"){Unsupported Features}

Decoding a file that uses any of the following fails with an
error whose message includes ``unsupported'', unless noted
otherwise.

Possible even in bitcode from current versions of LLVM:
@itemlist(
  @item{@bold{Wrapping @tt{inrange}s}: GEP constant
  expressions whose @tt{inrange} is empty or wraps around,
  which LLVM can represent, but textual IR cannot (see
  @rhombus(InRange, ~class)).},

  @item{@bold{Invalid UTF-8} in a string that is visited as
  a string, rather than as a byte string (see
  @secref("llvm-names")). This is not an error: the invalid
  bytes are replaced by @rhombus(Char"�").})

Written only by older versions:
@itemlist(
  @item{@bold{Typed pointers}, and other forms from before
  opaque pointers: records such as calls and loads without
  explicit types, bitcode versions other than 2, linkages
  that imply a comdat or DLL storage class, and old-style
  aliases.},

  @item{@bold{Removed constant expressions}: @tt{select},
  @tt{icmp}, @tt{fcmp}, and @tt{fneg}, the binary operations
  and casts that @rhombus(ModuleVisitor.const_binary) and
  @rhombus(ModuleVisitor.const_cast) do not have, and GEPs
  whose source type is scalable.},

  @item{@bold{Old @tt{callbr}s} of inline assembly without
  label constraints, whose indirect destinations were passed
  as @tt{blockaddress} arguments instead.},

  @item{@bold{Old debug information}: the layouts of records
  that versions before 8 wrote and that LLVM's reader
  upgrades by rewriting them, rather than only by filling in
  defaults. All of these predate opaque pointers. Decoding
  also fails for a field of such a record that LLVM's reader
  ignores in some layout but that is not 0, for bit 21 of
  the DIFlags of a node other than a subprogram (see
  @rhombus(DIFlag, ~annot)), and for a
  @tt{DIGlobalVariableExpression} without an expression.},

  @item{@bold{Dependent-library records}
  (@tt{MODULE_CODE_DEPLIB}), which LLVM's reader accepts but
  ignores, and which its writer has not written since long
  before the bitcode version that this library reads.})

Not readable by LLVM 23, either:
@itemlist(
  @item{@tt{switch} instructions with case ranges;},

  @item{files with several modules; and},

  @item{files of any epoch other than 0.})
