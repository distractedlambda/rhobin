#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/demangle open
      rhobin/disasm/relocation open
      rhobin/disasm/text open
      rhobin/disasm/visitor open
      rhombus open)

@(def disasm_eval = make_rhombus_eval())

@examples(
  ~eval: disasm_eval
  ~hidden:
    import:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/text open
      rhobin/elf/builder open
)

@title(~style: #'toc, ~tag: "disasm"){Disassembly}

@docmodule(~open, rhobin/disasm)

The @rhombusmodname(rhobin/disasm) library disassembles
relocatable object files, in the manner of @tt{llvm-objdump
-d}: it decodes the code sections of an ELF or Mach-O
object, for AArch64 or for x86 in its 64-bit or 32-bit form,
and presents the instructions in terms of the object's
symbols and relocations. It also disassembles raw code, such
as the output of a JIT compiler, in terms of whatever
symbols a program knows.

The library is a layer over the object-file libraries
@rhombusmodname(rhobin/elf) and
@rhombusmodname(rhobin/macho), and the instruction-set
libraries @rhombusmodname(rhobin/aarch64) and
@rhombusmodname(rhobin/x86), which know nothing about each
other; it decides which bytes are code, and what to call the
addresses and relocated fields that instructions refer to.

As in those libraries, there is no data structure for a
disassembled object. Instead, the function
@rhombus(disassemble) calls the methods of a
@tech(~key: "disassembly visitor"){visitor} for each
section, symbol, instruction, and so on. A program's own
subclass of @rhombus(ListingVisitor, ~class) extracts
whatever the program needs, and two visitors print what they
visit:
@itemlist(
  @item{a @rhombus(ListingPrinter, ~class) writes text in
  the style of @tt{llvm-objdump -d}, for people to read;
  and},

  @item{an @rhombus(AssemblyPrinter, ~class) writes GNU
  assembly that LLVM's assembler turns back into an object
  with the same contents and relocations.})

For example, given an object file with a function that
prints a message:

@examples(
  ~eval: disasm_eval
  ~defn:
    // Defines `greet`, which calls `puts("hello")`.
    def greet_bytes:
      def out = Port.Output.open_bytes()
      def b = ObjectBuilder(out)
      b.set_header(#'aarch64)
      def text:
        b.section(
          ".text", ~flags: {#'alloc, #'execinstr}, ~alignment: 4,
          // adrp x0, 0; add x0, x0, #0; b 0
          ~content: #"\x00\x00\x00\x90\x00\x00\x00\x91\x00\x00\x00\x14")
      def rodata = b.section(".rodata", ~flags: {#'alloc}, ~content: #"hello\0")
      def rela = b.relocation_section(".rela.text", ~alignment: 8)
      def symtab = b.symbol_table(".symtab", ~alignment: 8)
      b.symbol(
        symtab, "greet", ~section: text, ~size: 12,
        ~type: #'func, ~binding: #'global)
      def message:
        b.symbol(
          symtab, "message", ~section: rodata, ~size: 6,
          ~type: #'object, ~binding: #'global)
      def puts = b.symbol(symtab, "puts", ~binding: #'global)
      def rb = b.relocations(rela, symtab, text)
      rb.relocation(0, 275, message) // R_AARCH64_ADR_PREL_PG_HI21
      rb.relocation(4, 277, message) // R_AARCH64_ADD_ABS_LO12_NC
      rb.relocation(8, 282, puts) // R_AARCH64_JUMP26
      rb.finish()
      b.finish()
      out.get_bytes()
  ~repl:
    disassemble(
      greet_bytes,
      ListingPrinter(Port.Output.current(), ~relocations: #true))
    disassemble(greet_bytes, AssemblyPrinter(Port.Output.current()))
)

@deftech{Symbolization} is what makes this more than a
sequence of decoded instructions. Each relocation that
applies to an instruction is visited along with it (as a
@rhombus(Relocation, ~class), a format-neutral form of an
ELF or Mach-O relocation), and where it modifies a field of
the instruction (a branch target, an immediate, a
displacement, and so on), an @rhombus(Expr, ~class) spells
the field's new value as an assembler would: @tt{b puts},
@tt{add x0, x0, :lo12:message}, @tt{adrp x8,
_counter@"@"GOTPAGE}, @tt{movq ext_var@"@"GOTPCREL(%rip),
%rax}, and so on. A PC-relative target that no relocation
applies to (such as that of a branch within a section) is
given as a @rhombus(Location, ~class) instead, which the
text presents as a comment naming the nearest preceding
label (as in @tt{<classify+0x30>}), and which the assembly
presents as a label.

The @rhombusmodname(rhobin/disasm) module reexports
everything from the modules that the following sections
document, each of which can also be imported on its own. The
modules are in several packages, so that a program can
depend on only the parts that it uses:
@itemlist(
  @item{@tt{rhobin-disasm-decode-lib} has
  @rhombusmodname(rhobin/disasm/decode);},

  @item{@tt{rhobin-disasm-text-lib} has
  @rhombusmodname(rhobin/disasm/text) and
  @rhombusmodname(rhobin/disasm/demangle);},

  @item{@tt{rhobin-disasm-assembly-lib} has
  @rhombusmodname(rhobin/disasm/assembly);},

  @item{@tt{rhobin-disasm-common-lib}, on which those three
  depend, has the others; and},

  @item{@tt{rhobin-disasm-lib} has
  @rhombusmodname(rhobin/disasm) itself, with its
  @seclink("disasm-command-line"){command line}, and depends
  on all of them.})

@local_table_of_contents()

@include_section("disasm/visitors.scrbl")
@include_section("disasm/decode.scrbl")
@include_section("disasm/text.scrbl")
@include_section("disasm/assembly.scrbl")
@include_section("disasm/demangle.scrbl")
@include_section("disasm/visitor.scrbl")
@include_section("disasm/relocation.scrbl")
@include_section("disasm/target.scrbl")

@//=============================================================================
@section(~tag: "disasm-command-line"){Command Line}

The library includes a small @tt{objdump}, which prints an
ELF or Mach-O object file to its standard output, as text
(by default) or as assembly:

@verbatim(~indent: 2){
racket -l- rhobin/disasm @italic{flag} ... @italic{file}
}

The flags are:
@itemlist(
  @item{@tt{-r} or @tt{--reloc}: show the relocations of
  each line in the text, as by the @rhombus(~relocations)
  option of a @rhombus(ListingPrinter, ~class);},

  @item{@tt{--no-aliases}: print instructions without their
  preferred aliases, as by @rhombus(~aliases: #false);},

  @item{@tt{--intel}: print x86 instructions in Intel
  syntax, as by @rhombus(~syntax: #'intel);},

  @item{@tt{--no-show-raw-insn}: leave the bytes of
  instructions and data out of the text, as by
  @rhombus(~raw_bytes: #false);},

  @item{@tt{-S} or @tt{--assembly}: print assembly instead
  of text, as by an @rhombus(AssemblyPrinter, ~class);},

  @item{@tt{-j @italic{name}} or @tt{--section
  @italic{name}}: disassemble the sections that
  @italic{name} selects as code, as in a list given to
  @rhombus(disassemble) as @rhombus(~sections) (so that a
  Mach-O @italic{name} can be @tt{__TEXT,__text}, or just
  @tt{__text} for that section of any segment), instead of
  those that the object marks as code; it can be repeated,
  to name several sections;},

  @item{@tt{-C} or @tt{--demangle}: demangle names in the
  text with @tt{llvm-cxxfilt}, or with @tt{c++filt} if there
  is no @tt{llvm-cxxfilt}, as by
  @rhombus(filter_demangler) (with @tt{-_} for a
  Mach-O object); and},

  @item{@tt{--demangle-with @italic{command}}: demangle
  names in the text with @italic{command}, a program and its
  arguments, as by @rhombus(filter_demangler) (with
  exactly those arguments). The @italic{command} is split
  into words as a POSIX shell would split it, but without
  any expansions: at whitespace, except where single quotes
  enclose literal text, double quotes enclose text in which
  a backslash escapes @litchar{"}, @litchar{\},
  @litchar{$}, or @litchar{`}, or a backslash escapes the
  character after it. It is an error for a quote to be
  unterminated, or for the command to have no words.})

For example, the following disassembles an object (with
relocations, and with names demangled by @tt{llvm-cxxfilt}),
disassembles it again with names demangled by another
filter (whose path has a space in it), and then reassembles
it into another object with the same code and relocations:

@verbatim(~indent: 2){
racket -l- rhobin/disasm -r -C prog.o
racket -l- rhobin/disasm --demangle-with "'/opt/my tools/demangle' -v" prog.o
racket -l- rhobin/disasm -S prog.o > prog.s
llvm-mc -triple=x86_64-linux-gnu -filetype=obj prog.s -o prog2.o
}
