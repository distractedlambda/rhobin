#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/decode open
      rhobin/aarch64/operand open
      rhobin/aarch64/symbolize open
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

@title(~tag: "aarch64-guide"){AArch64 Guide}

This guide introduces the library by example.
@secref("aarch64-reference") has the details.

@//=============================================================================
@section(~tag: "aarch64-guide-printing"){Printing Instructions}

To print an instruction, @rhombus(decode) the word that
encodes it with a @rhombus(TextPrinter, ~class):

@examples(
  ~eval: aarch64_eval
  ~repl:
    decode(0x910003E0, TextPrinter())
)

The @tt{mov} is an alias of an @tt{add}, which a printer can
show instead:

@examples(
  ~eval: aarch64_eval
  ~repl:
    decode(0x910003E0, TextPrinter(~aliases: #false))
)

To print a piece of code, use @rhombus(decode_all), which
returns a list with the result for each word. Here, the code
is the instructions @tt{bl}, @tt{mov}, @tt{bl}, and
@tt{ret}, and starts at the address @rhombus(0x1000):

@examples(
  ~eval: aarch64_eval
  ~defn:
    def code:
      #"\x04\x00\x00\x94\xE0\x03\x01\xAA"
        ++ #"\xFD\xFF\xFF\x97\xC0\x03\x5F\xD6"
  ~repl:
    decode_all(code, TextPrinter(), ~address: 0x1000)
)

For the mnemonic and operands of the text as data, use a
@rhombus(NotationPrinter, ~class). It returns a
@rhombus(Notation, ~class), which a program can lay out or
highlight as it likes:

@examples(
  ~eval: aarch64_eval
  ~repl:
    def ldr :: Notation = decode(0xF8627820, NotationPrinter())
    ldr
    ldr.to_string(~separator: "\t")
)

@//=============================================================================
@section(~tag: "aarch64-guide-reading"){Extracting Information from Code}

To inspect instructions, define a subclass of
@rhombus(InstructionVisitor, ~class) that overrides its
@rhombus(instruction, ~datum) method. Whatever the method
returns is the result of @rhombus(decode).

For example, the following visitor returns the address that
a @tt{bl} instruction calls. It returns @rhombus(#false) for
any other instruction, and so does the inherited
@rhombus(InstructionVisitor.unknown) method for a word that
does not encode one.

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
  ~repl:
    decode_all(code, CallFinder(), ~address: 0x1000)
)

A visitor receives the architectural instruction, not its
preferred alias. To find every @tt{mov} between registers,
for instance, it has to look for an @tt{orr} with the zero
register, among others. The printers show what a visitor
receives, if @rhombus(~aliases) is @rhombus(#false):

@examples(
  ~eval: aarch64_eval
  ~repl:
    decode_all(
      code,
      NotationPrinter(~aliases: #false),
      ~address: 0x1000)
)

@//=============================================================================
@section(~tag: "aarch64-guide-symbols"){Showing Symbols}

A disassembler that knows the symbols of a program can print
them in place of addresses. To do so, override the
@rhombus(instruction, ~datum) method of a printer, and pass
it other operands. The function @rhombus(symbolize) replaces
the operand that can refer to a symbol, whichever it is,
with a @rhombus(Symbolic, ~class) expression.

The following printer takes a map from addresses to names,
and prints the name of a target that has one:

@examples(
  ~eval: aarch64_eval
  ~defn:
    class NamePrinter(names :: Map):
      extends TextPrinter
      override method instruction(
        address, word, opcode, operands, quirk
      ):
        def name:
          for any (op in operands):
            match op
            | Target(target): names.get(target, #false)
            | ~else: #false
        def named_operands:
          name && symbolize(
            opcode, operands, Symbolic(name),
            ~quirk: quirk)
        super.instruction(
          address, word, opcode,
          named_operands || operands,
          quirk)
  ~repl:
    decode_all(
      code,
      NamePrinter({0x1010: "helper"}),
      ~address: 0x1000)
)

In a relocatable object, relocations say what an instruction
refers to, and the word itself holds a placeholder. The
expression then includes the relocation operator that LLVM's
assembler expects. The following prints an instruction with
a given expression, or returns @rhombus(#false) if it has no
operand that a relocation could modify:

@examples(
  ~eval: aarch64_eval
  ~defn:
    class ExpressionPrinter(text :: String):
      extends InstructionVisitor
      override method instruction(
        address, word, opcode, operands, quirk
      ):
        def ops:
          symbolize(
            opcode, operands, Symbolic(text),
            ~quirk: quirk)
        ops && TextPrinter().instruction(
          address, word, opcode, ops, quirk)
  ~repl:
    decode(0x90000000, ExpressionPrinter("foo"))
    decode(0x91000000, ExpressionPrinter(":lo12:foo"))
    decode(0xF9400001, ExpressionPrinter(":got_lo12:foo"))
    decode(0xD2A00000, ExpressionPrinter(":abs_g1:foo"))
    decode(0x91400000, ExpressionPrinter(":tprel_hi12:foo"))
    decode(0x94000010, ExpressionPrinter(".+0x40"))
    decode(0xD65F03C0, ExpressionPrinter("foo"))
)
