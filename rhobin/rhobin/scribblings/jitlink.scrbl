#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhombus open
      ffi open
      rhobin/elf
      rhobin/jitlink
      rhobin/macho)

@(def ffi_doc = ModulePath'lib("rhombus/ffi/scribblings/rhombus-ffi.scrbl")')

@title(~tag: "jitlink"){In-Memory Linking}

@docmodule(rhobin/jitlink)

The @rhombusmodname(rhobin/jitlink) library links
relocatable object files into the running process, making
the functions and data that they define available as
pointers in the sense of @rhombusmodname(ffi). It is
intended as the last stage of a JIT compiler: code can be
compiled to an object file (with LLVM, for example), and
then loaded and called without ever being written to a file
or linked into a shared library.

A @rhombus(jitlink.Linker, ~class) owns a namespace of
symbols, to which objects contribute their definitions, and
from which they take the definitions that they refer to.
Adding an object loads it into memory that the linker maps
for it, resolves each of its references (to a definition in
the same object, to one already in the namespace, or else to
an export of one of the linker's dynamic libraries),
relocates it accordingly, and finally adds its global
symbols to the namespace. Linking is eager; that is, every
reference must resolve as its object is added, so an object
can refer only to definitions that precede it, or to those
of the objects added along with it (as a @tech{batch});
mutually-dependent objects must therefore be added
together.

@rhombusblock(
  import:
    ffi open
    rhobin/jitlink

  def linker = jitlink.Linker()
  linker.add_library(Lib.load(#false)) // for the C library
  linker.define(
    "log_value",
    cast ~from ((int_t) -> void_t) ~to (ptr_t) (fun (n): println(n)))
  linker.add_object(compile(source)) // a byte string
  def entry = cast (() -> int_t) linker.resolve("entry")
  entry()
)

@local_table_of_contents()

@//=============================================================================
@section(~tag: "jitlink-linker"){Linkers}

@doc(
  class jitlink.Linker():
    constructor ()
){
  A @deftech{linker}, which owns a namespace of symbols and
  the memory that holds the code and data of the objects
  added to it.

  Each object's code and data are loaded into fresh pages,
  which are mapped readable and executable for code,
  readable for read-only data (including the entries of the
  object's global offset table), and readable and writable
  for other data; nothing is ever written to a page after
  its object is loaded, except by the object's own code
  (or code given pointers to its data). Memory is never
  freed piecemeal: there is no way to remove a symbol or an
  object, and all of a linker's memory is unmapped together
  once the linker itself becomes unreachable.

  It is undefined behavior to use anything that a linker has
  loaded once the linker is unreachable, whether by calling
  a function derived from a pointer that
  @rhombus(jitlink.Linker.resolve) returned, by
  dereferencing such a pointer, or by returning into (or
  otherwise running) loaded code; a program must therefore
  keep a linker reachable for as long as it might use
  anything loaded by it.

  All methods of a linker can be called concurrently from
  multiple Rhombus threads, whether coroutine threads or
  parallel threads. Each change to the namespace is atomic,
  so that resolution sees either all or none of a
  @tech{batch}'s definitions, and a batch that fails to load
  contributes none of them (and its memory is unmapped
  immediately);
  moreover, a thread that resolves a symbol sees the loaded
  code and data that the symbol leads to, without any
  synchronization of its own with the thread that loaded
  them. Changes exclude each other using a lock, which is
  held throughout each change (including the whole of
  linking a @tech{batch}, so that batches are linked one at
  a time, even by parallel threads) but which a resolution
  never takes.
}

@doc(
  method (linker :: jitlink.Linker).add_object(
    obj :: Bytes || elf.Object || macho.Object
  ) :: Void
  method (linker :: jitlink.Linker).add_objects(
    objs :: List.of(Bytes || elf.Object || macho.Object)
  ) :: Void
){
  Loads @rhombus(obj) (the first form) or every object of
  @rhombus(objs) (the second form), resolves their
  references, relocates them, and adds their global symbols
  to the namespace of @rhombus(linker). The objects added by
  one call form a @deftech{batch}, which is linked as if its
  objects were a single object; in particular, its objects
  can refer to each other, and are loaded together into one
  region of memory, so that references between them work
  just as references within an object do. A byte string is
  decoded as an ELF or Mach-O object according to its first
  bytes (as by @rhombus(elf.Object.from_bytes) or
  @rhombus(macho.Object.from_bytes)).

  Each object must be a 64-bit, little-endian object for the
  host's architecture, which must be x86-64 or AArch64.
  Either format is accepted on either Linux or macOS (and a
  batch can mix them), since nothing about loading an object
  depends on the operating system; whether its code then
  works, however, depends on whether it is compatible with
  the host's ABI and libraries. The sections that are
  loaded, and the relocations that are supported, are
  described in @secref("jitlink-objects").

  Symbol names are those that C code would use: the leading
  underscore of a Mach-O symbol name is removed (so that,
  for example, @tt{_main} is known as @tt{main}), while ELF
  symbol names are used as they are. Every global symbol is
  added to the namespace, regardless of its visibility;
  from the perspective of an object, all of the code in a
  linker forms a single @italic{linkage unit}, within which
  hidden symbols are just as visible as any others. Local
  symbols are not added. Symbol names are byte strings, as
  in @rhombusmodname(rhobin/elf) and
  @rhombusmodname(rhobin/macho), and need not be UTF-8; a
  name given as a string (to
  @rhombus(jitlink.Linker.define) or
  @rhombus(jitlink.Linker.resolve)) stands for its UTF-8
  encoding, so @rhombus("main") and @rhombus(#"main") name
  the same symbol.

  A reference resolves to a definition in the same batch if
  there is one, then to a definition in the namespace, and
  finally to an export of one of the linker's libraries (in
  the order that they were added). Of a batch's definitions
  of a name, a non-weak definition takes precedence over
  common symbols, which take precedence over weak
  definitions; there can be only one non-weak definition,
  while common symbols are merged into one (of the largest
  of their sizes and alignments), and the first of several
  weak definitions (in the order of @rhombus(objs)) takes
  precedence over the rest. Unless it is non-weak, the
  definition that takes precedence gives way in turn to an
  existing definition in the namespace (but @italic{not} to
  a library's export), so that all references to it,
  including those within the batch, resolve to the existing
  definition instead; a common symbol is otherwise allocated
  as zero-filled data. A weak reference that does not
  resolve refers to the null address. An undefined symbol
  that nothing loaded refers to (because only unwind or
  debug information does, for example) need not resolve.

  A call or jump to a function that is not in the same batch
  goes directly to it when the function is within range of
  the branch (that is, within 2 GiB on x86-64, or 128 MiB on
  AArch64), and otherwise through a stub, which can reach
  any address. Data that is not in the same batch, however,
  can be reached only through an entry of the global offset
  table or an absolute address, since the linker places each
  batch wherever the operating system maps its memory; code
  that refers to data in other batches (or libraries) should
  therefore be compiled as position-independent (e.g., with
  @tt{-fPIC}), or for the large code model.

  Adding objects fails with an error, leaving the linker
  unchanged, when an object is malformed or is for a
  different architecture, when it uses a feature that is not
  supported, when a reference does not resolve (and is not
  weak), when a batch has more than one non-weak definition
  of a name, when a non-weak definition conflicts with an
  existing definition, or when a relocated value does not
  fit where it is to be stored. When a batch fails, none of
  its objects are added, and the error identifies an object
  (where it needs to) by its position in @rhombus(objs),
  counting from 0.

  @margin_note{Static initializers and finalizers (such as
  C++ constructors of global objects) are not supported,
  since a JIT compiler has little use for them. Sections
  that list them are loaded like any other data, but the
  functions are not run.}
}

@doc(
  method (linker :: jitlink.Linker).add_library(lib :: Lib)
    :: Void
){
  Adds @rhombus(lib) to the dynamic libraries of
  @rhombus(linker), which are searched (in the order that
  they were added) for references that no definition
  satisfies, and by @rhombus(jitlink.Linker.resolve). For
  example, @rhombus(Lib.load(#false)) makes the symbols
  already loaded in the process (including those of the C
  library) available.

  A library's exports are found by name as needed, rather
  than added to the namespace; they therefore never conflict
  with definitions, and a definition always takes
  precedence over an export with the same name.
}

@doc(
  method (linker :: jitlink.Linker).define(
    name :: Bytes || ReadableString,
    ptr :: ptr_t
  ) :: Void
){
  Adds @rhombus(name) to the namespace of @rhombus(linker),
  defined as the address of @rhombus(ptr), which can point
  to either a function (such as a callback into Rhombus,
  created with @rhombus(cast)) or data. The linker keeps
  @rhombus(ptr) reachable for as long as it is reachable
  itself, which in particular keeps a callback alive for as
  long as loaded code might call it.

  Defining a name fails with an error if the name is already
  defined, whether by an object or by a previous
  @rhombus(jitlink.Linker.define); a definition from a
  library does not count, however.

  It is undefined behavior for @rhombus(ptr) to be a
  @tech(~doc: ffi_doc){gcable pointer}
  to memory that the garbage collector might move (as it
  might for memory allocated with @rhombus(new) without
  @rhombus(~immobile) or @rhombus(~manual)), since the
  address is what objects see; callbacks are immobile.
}

@doc(
  method (linker :: jitlink.Linker).resolve(
    name :: Bytes || ReadableString,
    ~fail: fail :: maybe(() -> maybe(ptr_t)) = #false
  ) :: maybe(ptr_t)
){
  Returns a pointer to what @rhombus(name) refers to in
  @rhombus(linker), whether a function or data: a definition
  in the namespace if there is one, and otherwise an export
  of one of the linker's libraries. For a name defined with
  @rhombus(jitlink.Linker.define), the result is the pointer
  that it was defined with.

  If @rhombus(name) is not found, the result is that of
  calling @rhombus(fail), or (if @rhombus(fail) is
  @rhombus(#false)) an error is thrown, as for
  @rhombus(Lib.find).
}

@//=============================================================================
@section(~tag: "jitlink-objects"){Supported Objects}

The library loads the allocatable sections of an ELF object
(i.e., those with the @rhombus(#'alloc) flag), and every
section of a Mach-O object outside of the @tt{__DWARF},
@tt{__LD}, and @tt{__LLVM} segments (except for those with
the @rhombus(#'debug) attribute); in either case, though,
unwind information (in @tt{.eh_frame} or @tt{__eh_frame})
is not loaded. Section groups are not treated specially:
every section of a group is loaded, and duplicate
definitions are resolved as weak symbols, which is also how
ELF's unique symbols (those with the @rhombus(#'gnu_unique)
binding) are treated.

The supported ELF relocations are:
@itemlist(
  @item{for x86-64, @tt{R_X86_64_64}, @tt{R_X86_64_32},
  @tt{R_X86_64_32S}, @tt{R_X86_64_PC32},
  @tt{R_X86_64_PC64}, @tt{R_X86_64_PLT32}, and the
  @tt{GOTPCREL} family (@tt{R_X86_64_GOTPCREL},
  @tt{R_X86_64_GOTPCRELX}, @tt{R_X86_64_REX_GOTPCRELX}, and
  @tt{R_X86_64_CODE_4_GOTPCRELX}), the last of which are
  not relaxed; and},

  @item{for AArch64, the absolute and PC-relative data
  relocations (@tt{R_AARCH64_ABS64} through
  @tt{R_AARCH64_PREL16}), the unsigned @tt{MOVW_UABS}
  relocations, @tt{R_AARCH64_ADR_PREL_LO21},
  @tt{R_AARCH64_ADR_PREL_PG_HI21},
  @tt{R_AARCH64_ADD_ABS_LO12_NC}, the
  @tt{LDST@italic{n}_ABS_LO12_NC} relocations, the branch
  relocations (@tt{R_AARCH64_CALL26},
  @tt{R_AARCH64_JUMP26}, @tt{R_AARCH64_CONDBR19}, and
  @tt{R_AARCH64_TSTBR14}), @tt{R_AARCH64_LD_PREL_LO19},
  @tt{R_AARCH64_ADR_GOT_PAGE}, and
  @tt{R_AARCH64_LD64_GOT_LO12_NC}.},
)

All Mach-O relocation types for x86-64 and arm64 are
supported, in the forms that compilers produce, except for
those of thread-local variables and (on arm64) authenticated
pointers.

The following are not supported:
@itemlist(
  @item{thread-local storage;},

  @item{ELF indirect functions (@rhombus(#'gnu_ifunc)
  symbols), and ELF relocation sections without addends
  (which compilers for x86-64 and AArch64 do not produce);},

  @item{Mach-O scattered relocations, alias
  (@tt{N_INDR}) symbols, and sections of symbol stubs or
  symbol pointers (which compilers do not produce in
  relocatable objects);},

  @item{sections aligned more strictly than the page size;
  and},

  @item{static initializers and finalizers, which are loaded
  but not run.},
)

@margin_note{Since unwind information is not registered
with the system's unwinder, exceptions cannot propagate
through loaded code, and debuggers and profilers cannot
unwind its frames reliably.}
