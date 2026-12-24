#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/decode open
      rhobin/aarch64/operand open
      rhobin/aarch64/text open
      rhobin/aarch64/visitor open
      rhombus open:
        except: Name)

@(def aarch64_eval = make_rhombus_eval())

@examples(
  ~eval: aarch64_eval
  ~hidden:
    import rhobin/aarch64 open
)

@title(~tag: "aarch64-overview"){Overview}

An instruction is a call to a method of a
@deftech(~key: "AArch64 visitor"){visitor}, which is an
instance of @rhombus(InstructionVisitor, ~class). The
decoder, @rhombus(decode), makes the call for a
@deftech{word}: the 32-bit number that encodes the
instruction (which is stored in memory in little-endian byte
order, regardless of the byte order of data). What the
method returns is up to the visitor, and @rhombus(decode)
returns it in turn, so that the visitor determines what an
instruction is decoded @italic{to}.

A visitor receives the @italic{architectural} instruction:
an opcode (the mnemonic that the Arm Architecture Reference
Manual gives the instruction, never that of an alias) and a
list of typed operands (registers, immediates, memory
addressing modes, PC-relative targets as absolute addresses,
and so on; see @secref("aarch64-operands")), along with the
word itself and the address that it was decoded at.

A program that inspects code defines a visitor of its own.
The following one returns the address that a @tt{bl}
instruction calls, and @rhombus(#false) for any other word,
which is what the inherited
@rhombus(InstructionVisitor.unknown) method returns, too.
With @rhombus(decode_all), which returns a list with the
result for each word, it finds the calls in a piece of code:

@examples(
  ~eval: aarch64_eval
  ~defn:
    class CallFinder():
      extends InstructionVisitor
      override method instruction(
        address, word, opcode, operands, quirk
      ):
        match operands
        | [Target(callee)] when opcode == #'bl: callee
        | ~else: #false
    // bl 0x1010; mov x0, x1; bl 0xffc; ret
    def code:
      #"\x04\x00\x00\x94\xE0\x03\x01\xAA"
        ++ #"\xFD\xFF\xFF\x97\xC0\x03\x5F\xD6"
  ~repl:
    decode_all(code, CallFinder(), ~address: 0x1000)
)

The printers are visitors as well. An instruction passes
through two more representations on its way to text:
@itemlist(
  @item{A @rhombus(Notation, ~class), which a
  @rhombus(NotationPrinter, ~class) returns: the mnemonic
  and operands to print, after choosing the instruction's
  preferred alias (such as @tt{mov} for an @tt{orr}, or
  @tt{cset} for a @tt{csinc}), if any.},

  @item{Text, which a @rhombus(TextPrinter, ~class) returns,
  in the syntax of LLVM's assembler and disassembler.
  Printing an instruction and assembling the text with
  @tt{llvm-mc} gives back the original word, or an
  equivalent encoding of the same instruction, if LLVM's
  assembler accepts it.})

@examples(
  ~eval: aarch64_eval
  ~repl:
    decode(0x910003E0, NotationPrinter())
    decode_all(code, TextPrinter(), ~address: 0x1000)
    decode_all(
      code,
      TextPrinter(~aliases: #false),
      ~address: 0x1000)
)

Since a visitor is just an object with methods, one can also
wrap another: a disassembler that knows the symbols of an
object replaces the operands that refer to them (see
@secref("aarch64-symbolization")) before passing an
instruction on to a printer.
