#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/disasm/assembly open
      rhobin/disasm/decode open
      rhobin/disasm/demangle open
      rhobin/disasm/text open
      rhombus open)

@title(~tag: "disasm-command-line"){Command Line}

The @rhombusmodname(rhobin/disasm) module is also a program,
like a small @tt{objdump}. It prints an ELF or Mach-O object
file to its standard output, as text (by default) or as
assembly:

@verbatim(~indent: 2){
racket -l- rhobin/disasm @italic{flag} ... @italic{file}
}

For example, the following disassembles an object, showing
its relocations and demangling its names:

@verbatim(~indent: 2){
racket -l- rhobin/disasm -r -C prog.o
}

The following reassembles it into another object with the
same contents and relocations:

@verbatim(~indent: 2){
racket -l- rhobin/disasm -S prog.o > prog.s
llvm-mc -triple=x86_64-linux-gnu -filetype=obj prog.s -o prog2.o
}

@//=============================================================================
@section(~tag: "disasm-command-line-flags"){Flags}

These flags choose what to print, and how:
@itemlist(
  @item{@tt{-S} or @tt{-@""-assembly}: print assembly, with
  an @rhombus(AssemblyPrinter, ~class), instead of text,
  with a @rhombus(ListingPrinter, ~class).},

  @item{@tt{-j @italic{name}} or @tt{-@""-section
  @italic{name}}: disassemble the sections that
  @italic{name} selects as code, instead of those that the
  object marks as code. The flag can be repeated, to name
  several sections. The names are those of the
  @rhombus(~sections) argument of @rhombus(disassemble), so
  for Mach-O, a @italic{name} can be @tt{__TEXT,__text}, or
  just @tt{__text} for that section of any segment.})

The following flags correspond to arguments of the printers.
Assembly always has relocations, and never has raw bytes or
demangled names, so only the text depends on the last four:

@table(
  [@elem{Flag}, @elem{Argument}, @elem{Effect}],
  [@elem{@tt{-@""-no-aliases}}, @rhombus(~aliases: #false), @elem{print instructions without their preferred aliases}],
  [@elem{@tt{-@""-intel}}, @rhombus(~syntax: #'intel), @elem{print x86 instructions in Intel syntax}],
  [@elem{@tt{-r}, @tt{-@""-reloc}}, @rhombus(~relocations: #true), @elem{show the relocations of each line}],
  [@elem{@tt{-@""-no-show-raw-insn}}, @rhombus(~raw_bytes: #false), @elem{leave out the bytes of instructions and data}],
  [@elem{@tt{-C}, @tt{-@""-demangle}}, @rhombus(~demangle), @elem{demangle names with the usual program}],
  [@elem{@tt{-@""-demangle-with @italic{command}}}, @rhombus(~demangle), @elem{demangle names with a given command}],
)

@//=============================================================================
@section(~tag: "disasm-command-line-demangling"){Demangling}

The flags for demangling run a program, as
@rhombus(filter_demangler) does:
@itemlist(
  @item{@tt{-C} runs @tt{llvm-cxxfilt}, or @tt{c++filt} if
  there is no @tt{llvm-cxxfilt}. For a Mach-O object, it
  passes the flag @tt{-_}, for the underscore that starts
  every C symbol.},

  @item{@tt{-@""-demangle-with @italic{command}} runs
  @italic{command}, a program and its arguments, exactly as
  given.})

For example, the following runs a program whose path has a
space in it:

@verbatim(~indent: 2){
racket -l- rhobin/disasm --demangle-with "'/opt/my tools/demangle' -v" prog.o
}

The @italic{command} is split into words at whitespace, as a
POSIX shell would split it, but without any expansions:
@itemlist(
  @item{Single quotes enclose literal text.},

  @item{Double quotes enclose text in which a backslash
  escapes @litchar{"}, @litchar{\}, @litchar{$}, or
  @litchar{`}.},

  @item{Outside quotes, a backslash escapes the character
  after it.})

It is an error for a quote to be unterminated, or for the
@italic{command} to have no words.
