#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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
  file. The @rhombus(source) is either the file's contents
  or a port to read them from, until an end-of-file. This is
  the same as decoding the file with an
  @rhombus(ElfGraphBuilder, ~class).

  It is an error if the object file is malformed (see
  @rhombus(decode)), or if it uses a feature that is not
  supported.
}

@doc(
  class ElfGraphBuilder():
    extends ObjectVisitor
    nonfinal
){
  A @tech(~key: "ELF visitor"){visitor} that makes a
  @tech{link graph} of the object that it visits, which its
  @rhombus(ObjectVisitor.finish) method returns.
  @secref("jitlink-graph-builders") describes how to use it.

  For example, assuming that @rhombus(code) has the
  instructions of a function that returns an integer, the
  following loads the function as @tt{answer}:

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

  An object can have only one symbol table. It needs no
  string tables, and those have no effect on the graph;
  neither do section groups, links between sections, and
  tables of extended section indices.

  Whether each relocation fits in its section is checked
  only once a @rhombus(Linker, ~class) links the graph.
}

@//=============================================================================
@section(~tag: "jitlink-elf-objects"){Supported ELF Objects}

The sections that are loaded are those with the
@rhombus(#'alloc) flag, other than @tt{.eh_frame}.

Section groups are not treated specially. Every section of a
group is loaded, and only the weakness of the symbols in it
lets several objects define the same ones (see
@secref("jitlink-definitions")). The definitions of ELF's
unique symbols (those with the @rhombus(#'gnu_unique)
binding) are treated as weak, too.

The supported relocations for x86-64 are:

@table(
  [@elem{Relocations}, @elem{Value}],
  [@tt{R_X86_64_NONE}, @elem{none (ignored)}],
  [@tt{R_X86_64_64}, @elem{64-bit address}],
  [@elem{@tt{R_X86_64_32}, @tt{R_X86_64_32S}}, @elem{32-bit address}],
  [@elem{@tt{R_X86_64_PC32}, @tt{R_X86_64_PC64}}, @elem{PC-relative address}],
  [@tt{R_X86_64_PLT32}, @elem{branch}],
  [@elem{@tt{R_X86_64_GOTPCREL}, @tt{R_X86_64_GOTPCRELX}}, @elem{global offset table entry}],
  [@elem{@tt{R_X86_64_REX_GOTPCRELX}, @tt{R_X86_64_CODE_4_GOTPCRELX}}, @elem{global offset table entry}],
)

References to entries of the global offset table are never
relaxed into direct ones.

The supported relocations for AArch64 are:

@table(
  [@elem{Relocations}, @elem{Value}],
  [@tt{R_AARCH64_NONE}, @elem{none (ignored)}],
  [@elem{@tt{R_AARCH64_ABS@italic{n}}, for 16, 32, and 64 bits}, @elem{address}],
  [@elem{@tt{R_AARCH64_PREL@italic{n}}, for 16, 32, and 64 bits}, @elem{PC-relative address}],
  [@elem{@tt{R_AARCH64_MOVW_UABS_G@italic{n}}, with or without @tt{_NC}}, @elem{part of an address}],
  [@elem{@tt{R_AARCH64_ADR_PREL_LO21}, @tt{R_AARCH64_LD_PREL_LO19}}, @elem{PC-relative address}],
  [@tt{R_AARCH64_ADR_PREL_PG_HI21}, @elem{PC-relative page}],
  [@elem{@tt{R_AARCH64_ADD_ABS_LO12_NC}, @tt{R_AARCH64_LDST@italic{n}_ABS_LO12_NC}}, @elem{offset in a page}],
  [@elem{@tt{R_AARCH64_CALL26}, @tt{R_AARCH64_JUMP26}}, @elem{branch}],
  [@elem{@tt{R_AARCH64_CONDBR19}, @tt{R_AARCH64_TSTBR14}}, @elem{conditional branch}],
  [@elem{@tt{R_AARCH64_ADR_GOT_PAGE}, @tt{R_AARCH64_LD64_GOT_LO12_NC}}, @elem{global offset table entry}],
)

Besides what @secref("jitlink-unsupported") lists, the
following are not supported:
@itemlist(
  @item{indirect functions (symbols of type
  @rhombus(#'gnu_ifunc));},

  @item{symbols with a @rhombus(ReservedSection, ~class),
  and bindings specific to a system or processor, other than
  @rhombus(#'gnu_unique); and},

  @item{relocation sections without addends, unless they are
  for sections that are not loaded. Compilers for x86-64 and
  AArch64 do not produce them.})
