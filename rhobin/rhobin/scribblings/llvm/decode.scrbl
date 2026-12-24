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
  Decodes a bitcode file, which is either @rhombus(source)
  itself or read from it (until an end-of-file), visits its
  module with the @rhombus(visitor), and returns the result
  of the visitor's @rhombus(ModuleVisitor.finish) method,
  which it calls last. Decoding with a
  @rhombus(ModuleBuilder, ~class) therefore copies a module,
  and decoding with a @rhombus(TextPrinter, ~class) prints
  it. The file may start with the wrapper header that Apple
  platforms use, and may end with padding, of zeros or (as
  in LLVM) of up to 8 bytes of anything.

  If the visitor's @rhombus(ModuleVisitor.define) returns
  @rhombus(#false) for a function, as it does by default,
  that function's body is skipped, which costs little. The
  function's metadata attachments are visited even so, and
  if it has any, so are the metadata nodes that only this
  function uses.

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
  before their @rhombus(ModuleVisitor.finish) method is
  called.

  See @secref("llvm-visitors") for an example.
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
  @rhombus(ModuleVisitor.int),
  @rhombus(ModuleVisitor.float), or
  @rhombus(ModuleVisitor.byte), and with
  @rhombus(ModuleVisitor.null) only for other types. An
  empty aggregate is a @tt{zeroinitializer}, too.},

  @item{LLVM writes arrays and fixed-length vectors whose
  elements are all numbers of the types that
  @rhombus(ModuleVisitor.data) allows (including splats of
  integers and floating-point numbers, such as @tt{splat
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
  @rhombus(DIFlag, ~annot)), and a
  @tt{DIGlobalVariableExpression} without an expression.},

  @item{The constant expressions that LLVM 23 no longer has
  (although older versions wrote them): @tt{select},
  @tt{icmp}, @tt{fcmp}, and @tt{fneg}, the binary operations
  and casts that @rhombus(ModuleVisitor.const_binary) and
  @rhombus(ModuleVisitor.const_cast) do not have, and GEPs
  whose source type is scalable.},

  @item{GEP constant expressions whose @tt{inrange} is empty
  or wraps around, which LLVM can represent (but textual IR
  cannot); see @rhombus(InRange, ~class).},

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
