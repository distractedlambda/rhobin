#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/x86/decode open
      rhobin/x86/encoding open
      rhobin/x86/field open
      rhobin/x86/operand open
      rhobin/x86/text open
      rhobin/x86/visitor open
      rhombus open)

@title(~tag: "x86-visitors"){Visitor Conventions}

A @deftech(~key: "x86 visitor"){visitor} is an instance of
@rhombus(InstructionVisitor, ~class). It has two methods:
@rhombus(InstructionVisitor.instruction) visits an
instruction, and @rhombus(InstructionVisitor.unknown) visits
bytes that do not decode as one.

@//=============================================================================
@section(~tag: "x86-visitor-results"){Results}

The decoder calls one method for each instruction, and what
the method returns is the result:
@itemlist(
  @item{@rhombus(decode) returns it as it is; and},

  @item{@rhombus(decode_all) returns a list with the result
  for every instruction, in order.})

By default, both methods do nothing and return
@rhombus(#false).

@//=============================================================================
@section(~tag: "x86-mnemonics"){Mnemonics}

The mnemonic of an instruction is a symbol, spelled as in
LLVM's Intel syntax, such as @rhombus(#'mov),
@rhombus(#'vfmadd213sd), or @rhombus(#'fucompi). It can
differ from the one in the instruction's text:
@itemlist(
  @item{It never has an AT&T size suffix, so that of
  @tt{movl} is @rhombus(#'mov).},

  @item{It does not reflect the predicate aliases of
  comparisons (see @rhombus(TextPrinter, ~class)), so that
  of @tt{cmpeqps} is @rhombus(#'cmpps).})

Many encodings share a mnemonic, and one mnemonic can even
name unrelated instructions, as @tt{movsd} does. The types
and sizes of the operands tell them apart.

@//=============================================================================
@section(~tag: "x86-operand-order"){Operand Order}

The operands of an instruction are in Intel's order, with
the destination first, whatever the syntax that they are
later printed in.

They include the implicit operands that LLVM shows, such as
the @tt{%st(0)} of an x87 instruction, or the memory
operands of a string instruction. The implicit count of 1 of
a shift is included too, as an @rhombus(Immediate, ~class)
of size @rhombus(0), which is not printed.

@//=============================================================================
@section(~tag: "x86-visitor-calls"){Calling a Visitor}

The arguments of @rhombus(InstructionVisitor.instruction)
are the parts of a single instruction, and belong together.
A program that calls the method itself, such as to print an
instruction that it received from the decoder, should pass
on the same arguments. It can change only the operands, and
only in the ways that @rhombus(symbolize) does.

A printer does not check that its arguments correspond to
each other.

The annotation of a method's argument is what the decoder
passes, and what any other caller should pass. The methods
of @rhombus(InstructionVisitor, ~class) itself accept
anything.
