#lang rhombus/scribble/manual

@(import:
    meta_label:
      ffi open
      rhobin/elf/builder open
      rhobin/elf/decode open
      rhobin/elf/handle open
      rhobin/elf/symbol open
      rhobin/elf/visitor open
      rhobin/jitlink/elf open
      rhobin/jitlink/linker open
      rhombus open:
        except: Symbol)

@title(~tag: "jitlink-elf"){Graphs of ELF Objects}

@docmodule(~open, rhobin/jitlink/elf)

@doc(
  fun elf_graph(source :: Bytes || Port.Input) :: LinkGraph
){
  Makes a @tech{link graph} of an ELF relocatable object
  file, which is either @rhombus(source) itself or read from
  it (until an end-of-file). This is the same as decoding
  the file with an @rhombus(ElfGraphBuilder, ~class).

  Making a graph fails with an error if the object file is
  malformed (see @rhombus(decode)), or if it uses a feature
  that is not supported.
}

@doc(
  class ElfGraphBuilder():
    extends ObjectVisitor
    nonfinal
){
  A @tech(~key: "ELF visitor"){visitor} that makes a
  @tech{link graph} of the object that it visits, which its
  @rhombus(ObjectVisitor.finish) method returns.

  A compiler can call its methods just as it would call
  those of an @rhombus(ObjectBuilder, ~class), to link an
  object without writing and then decoding an object file.
  For example, assuming that @rhombus(code) has the
  instructions of a function that returns an integer:

  @rhombusblock(
    def b = ElfGraphBuilder()
    b.set_header(system.arch())
    def text:
      b.section(
        ".text", ~flags: {#'alloc, #'execinstr},
        ~alignment: 4, ~content: code)
    def symtab = b.symbol_table(".symtab")
    b.symbol(
      symtab, "answer", ~section: text, ~binding: #'global)

    def linker = Linker()
    linker.add_graph(b.finish())
    def answer = cast (() -> int_t) linker.resolve("answer")
  )

  The methods that visit sections and symbols return
  @tech(~key: "ELF handle"){handles}, which belong to the
  one object. As with an @rhombus(ObjectBuilder, ~class),
  the header comes first, and anything else can be visited
  in any order in which something is visited before what
  refers to it. The object needs no string tables, and
  neither those nor section groups and links have any effect
  on the graph. The relocations of a section that is not
  loaded are ignored; @rhombus(ObjectVisitor.relocations)
  nevertheless always returns a
  @rhombus(RelocationVisitor, ~class) (rather than
  @rhombus(#false)).

  A method fails with an error, and adds nothing, if it
  visits something that is not supported, if an argument is
  not a section or symbol of the same object, or if an
  argument could not come from an object file, such as a
  symbol name that contains a NUL character. An object can
  have only one symbol table. Whether each relocation fits
  in its section is checked only once a
  @rhombus(Linker, ~class) links the graph.
}

@//=============================================================================
@section(~tag: "jitlink-elf-objects"){Supported ELF Objects}

The sections that are loaded are the allocatable ones (i.e.,
those with the @rhombus(#'alloc) flag), other than
@tt{.eh_frame}. Section groups are not treated specially:
every section of a group is loaded, and duplicate
definitions are resolved as weak symbols, which is also how
ELF's unique symbols (those with the @rhombus(#'gnu_unique)
binding) are treated.

The supported relocations are:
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

Besides what @secref("jitlink-unsupported") lists, indirect
functions (@rhombus(#'gnu_ifunc) symbols) are not supported,
and neither are relocation sections without addends (which
compilers for x86-64 and AArch64 do not produce), except for
sections that are not loaded.
