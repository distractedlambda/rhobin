#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/aarch64/decode open
      rhobin/aarch64/memory open
      rhobin/aarch64/operand open
      rhobin/aarch64/register open
      rhobin/aarch64/symbolize open
      rhobin/aarch64/text open
      rhobin/aarch64/visitor open
      rhombus open:
        except: Name)

@title(~tag: "aarch64-visitors"){Visitor Conventions}

A @deftech(~key: "AArch64 visitor"){visitor} is an instance
of @rhombus(InstructionVisitor, ~class), which has a method
for an instruction, and one for a word that does not encode
one.

This section describes how a visitor represents
instructions, which applies to the decoder and the printers
alike.

@//=============================================================================
@section(~tag: "aarch64-visitor-results"){Results}

By default, both methods do nothing and return
@rhombus(#false).

What a method returns is up to the visitor. The decoder
returns it in turn, so the visitor determines what an
instruction is decoded @italic{to}: a string for a
@rhombus(TextPrinter, ~class), a @rhombus(Notation, ~class)
for a @rhombus(NotationPrinter, ~class), or anything else
for a program's own visitor.

@//=============================================================================
@section(~tag: "aarch64-words"){Words and Addresses}

Every A64 instruction is encoded as a @deftech{word}: a
32-bit number, which is stored in memory in little-endian
byte order, regardless of the byte order of data.

A method receives the word, along with the address that it
was decoded at. Addresses are 64-bit numbers, and the
decoder computes them modulo 2@superscript{64}, as the
processor does.

@//=============================================================================
@section(~tag: "aarch64-opcodes"){Opcodes}

An opcode is the mnemonic that the Arm Architecture
Reference Manual gives the instruction, as a symbol.
Examples are @rhombus(#'add), @rhombus(#'ubfm),
@rhombus(#'ldaddal), @rhombus(#'umov), and
@rhombus(#'fmlallbb).

It is never the mnemonic of an alias. An @tt{orr} that
prints as @tt{mov}, for instance, has the opcode
@rhombus(#'orr).

The conditional branches are special, since their mnemonics
include their conditions. Their opcodes are
@rhombus(#'#{b.cond}) and @rhombus(#'#{bc.cond}), and the
condition is their first operand, as a
@rhombus(Cond, ~class).

@//=============================================================================
@section(~tag: "aarch64-operand-lists"){Operands}

The operands are a list of @rhombus(Operand, ~class)s, in
the order of the instruction's architectural assembly
syntax; that is, as it prints without aliases. A shift or
extension is an operand of its own, which follows the
register or immediate that it modifies. A PC-relative
operand is an absolute address, as a
@rhombus(Target, ~class).

An opcode alone does not determine an encoding, since many
encodings share a mnemonic. The types of the operands
distinguish them, as for these forms of @tt{add}:

@table(
  [@elem{Third operand}, @elem{Example}],
  [@rhombus(Imm, ~class), @tt{add x0, x1, #0x10}],
  [@rhombus(Reg, ~class), @tt{add x0, x1, x2}],
  [@elem{@rhombus(Reg, ~class), then @rhombus(Shift, ~class)}, @tt{add x0, x1, x2, lsl #3}],
  [@elem{@rhombus(Reg, ~class), then @rhombus(Extend, ~class)}, @tt{add x0, x1, w2, sxtw}],
)

Likewise, an @tt{ldr} has an operand of a different class
for each addressing mode (see @secref("aarch64-memory")).

Together, an instruction's opcode and operands determine its
encoding, up to bits that the instruction ignores. A
@rhombus(Quirk, ~annot) accounts for those.

@//=============================================================================
@section(~tag: "aarch64-visitor-checks"){Annotations and Requirements}

The annotation of a method's argument is what the decoder
passes, and what the printers require. The methods of
@rhombus(InstructionVisitor, ~class) itself accept anything.

A program can call the methods of a visitor itself. In
particular, a visitor can wrap a printer, and pass on an
instruction with some of its operands replaced (see
@rhombus(symbolize)).

Nothing checks that the opcode, operands, and quirk of such
a call correspond to the word. If they do not, a printer may
return text that assembles to a different word, or that does
not assemble at all.
