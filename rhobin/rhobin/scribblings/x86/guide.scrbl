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

@(def x86_eval = make_rhombus_eval())

@examples(
  ~eval: x86_eval
  ~hidden:
    import rhobin/x86 open
)

@title(~tag: "x86-guide"){x86 Guide}

This guide introduces the library by example.
@secref("x86-reference") has the details.

@//=============================================================================
@section(~tag: "x86-guide-printing"){Printing Instructions}

To disassemble an instruction, @rhombus(decode) its bytes
with a @rhombus(TextPrinter, ~class). The text is in AT&T
syntax by default:

@examples(
  ~eval: x86_eval
  ~repl:
    decode(#"\x48\x8B\x44\x24\x08", TextPrinter())
    decode(#"\x48\x8B\x44\x24\x08", TextPrinter(~syntax: #'intel))
)

The function @rhombus(decode_all) decodes one instruction
after another, and returns a list of the results. Bytes that
are not an instruction are included, as @tt{.byte}
directives. Here, the last byte is the start of an
instruction that is cut short:

@examples(
  ~eval: x86_eval
  ~repl:
    def code = #"\x55\x48\x89\xE5\x5D\xC3\x0F"
    decode_all(code, TextPrinter())
)

Many instructions can be encoded in several ways, and the
text usually does not say which one the bytes have. Text
that LLVM's assembler turns back into the same bytes takes
the @tech{exact} mode:

@examples(
  ~eval: x86_eval
  ~repl:
    decode(#"\x8B\x80\x10\x00\x00\x00", TextPrinter())
    decode(#"\x8B\x80\x10\x00\x00\x00", TextPrinter(~exact: #true))
)

@//=============================================================================
@section(~tag: "x86-guide-reading"){Extracting Information from Code}

To inspect code, define a subclass of
@rhombus(InstructionVisitor, ~class). Its
@rhombus(instruction, ~datum) method receives the parts of
an instruction, and what it returns is the result of
@rhombus(decode).

The following visitor returns the mnemonic and the operands,
in Intel's order, with the destination first:

@examples(
  ~eval: x86_eval
  ~defn:
    class ShowParts():
      extends InstructionVisitor
      override method instruction(address, bytes, mnemonic, operands, encoding):
        [mnemonic, operands]
  ~repl:
    decode(#"\x48\x8B\x44\x24\x08", ShowParts())
    decode(#"\x83\xC0\xFF", ShowParts())
)

A visitor usually matches on the operands. The next one
finds the targets of direct calls, which are
@rhombus(Relative, ~class) operands. Its result for any
other instruction is @rhombus(#false), and so is the
inherited result for bytes that do not decode. The code
calls @rhombus(0x1106) (4358), the address in @tt{%rax}, and
@rhombus(0x1000) (4096):

@examples(
  ~eval: x86_eval
  ~defn:
    class CallTargets():
      extends InstructionVisitor
      override method instruction(address, bytes, mnemonic, operands, encoding):
        match operands
        | [Relative(target)] when mnemonic == #'call: target
        | ~else: #false
  ~repl:
    def results:
      decode_all(
        #"\x55\xE8\x00\x01\x00\x00\xFF\xD0\x5D\xE8\xF2\xFF\xFF\xFF",
        CallTargets(),
        ~address: 0x1000)
    results
    results.filter(~keep: (_ is_a Int))
)

A visitor can also call the methods of another. This one
pairs the text of each instruction with its address:

@examples(
  ~eval: x86_eval
  ~defn:
    class Listing(printer :: TextPrinter):
      extends InstructionVisitor
      override method instruction(address, bytes, mnemonic, operands, encoding):
        [address, printer.instruction(address, bytes, mnemonic, operands, encoding)]
      override method unknown(address, bytes):
        [address, printer.unknown(address, bytes)]
  ~repl:
    decode_all(code, Listing(TextPrinter()), ~address: 0x400)
)

@//=============================================================================
@section(~tag: "x86-guide-symbols"){Showing Symbols}

In an object file, an instruction that refers to a symbol
usually holds a placeholder, which a relocation tells the
linker how to fill in. To print the symbol instead, find the
@tech(~key: "x86 field"){field} that the relocation applies
to with @rhombus(fields), and replace its value with
@rhombus(symbolize), before passing the instruction on to a
printer.

The following visitor takes a map from the addresses of
relocations to the expressions to show:

@examples(
  ~eval: x86_eval
  ~defn:
    class SymbolPrinter(printer :: TextPrinter, relocations :: Map):
      extends InstructionVisitor
      override method instruction(address, bytes, mnemonic, operands, encoding):
        def new_operands:
          for values(ops = operands) (f in fields(operands, encoding)):
            match relocations.get(address + f.offset, #false)
            | text :: String:
                symbolize(ops, encoding, f.kind, Symbolic(text), ~relocated: #true)
                  || ops
            | ~else: ops
        printer.instruction(address, bytes, mnemonic, new_operands, encoding)
      override method unknown(address, bytes):
        printer.unknown(address, bytes)
)

Here is a load of the address of @tt{message} from the
global offset table, and a call of @tt{puts}, before and
after. Their relocations are at the addresses 3 and 8:

@examples(
  ~eval: x86_eval
  ~repl:
    def call_puts = #"\x48\x8B\x3D\x00\x00\x00\x00\xE8\x00\x00\x00\x00"
    decode_all(call_puts, TextPrinter())
    decode_all(
      call_puts,
      SymbolPrinter(
        TextPrinter(),
        { 3: "message@GOTPCREL", 8: "puts@PLT" }))
)

The result of @rhombus(symbolize) is @rhombus(#false) where
LLVM's assembler would not keep the size of the field, in
which case this visitor leaves the number as it is.
@secref("x86-symbolic-expressions") explains how an
expression relates to a relocation's addend.
