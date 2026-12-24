#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/decode open
      rhobin/aarch64/memory open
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

@title(~tag: "aarch64-symbolization"){Symbolization}

@docmodule(~open, rhobin/aarch64/symbolize)

A disassembler that knows an object's symbols and
relocations can present the values that refer to them
symbolically, by replacing an instruction's
@deftech{relocatable value} (the operand that a relocation
would modify, or that holds a PC-relative target) with a
@rhombus(Symbolic, ~class) expression. An instruction has at
most one relocatable value.

@doc(
  fun symbolize(
    opcode :: Symbol,
    operands :: List.of(Operand),
    sym :: Symbolic,
    ~quirk: quirk :: maybe(Quirk) = #false
  ) :: maybe(List.of(Operand))
){
  Returns the @rhombus(operands) of an instruction (as an
  @rhombus(InstructionVisitor, ~class) receives them), but
  with @rhombus(sym) in place of its
  @tech{relocatable value}, or returns @rhombus(#false) if
  it has none. More specifically, the relocatable value is
  one of the following:
  @itemlist(
    @item{The @rhombus(Target, ~class) of an instruction
    that has one: a branch (including @tt{tbz}, @tt{cbz},
    and the compare-and-branch instructions, whose other
    operands are kept), an @tt{adr} or @tt{adrp}, a literal
    load or prefetch, or one of the PC-relative
    authentications (@tt{autiasppc} and the like).},

    @item{The immediate of an @tt{add}, @tt{adds}, @tt{sub},
    or @tt{subs} (immediate), whose shift (if any) is
    kept.},

    @item{The immediate of a @tt{movz}, @tt{movn}, or
    @tt{movk}, whose shift is dropped, since the relocation
    operator in @rhombus(sym) determines which part of the
    value the instruction moves.},

    @item{The offset of an @tt{ldr}, @tt{str}, or @tt{prfm}
    (or one of their byte, halfword, and sign-extending
    variants), for general-purpose and FP/SIMD registers
    alike, with an unsigned immediate offset (i.e., a
    @rhombus(MemOffset, ~class)).})

  The result is also @rhombus(#false) if the instruction has
  a @rhombus(quirk), even though it has a relocatable value,
  since such an instruction prints as @tt{.inst} in some or
  all modes, which would leave out @rhombus(sym).
  Consequently, the text of the instruction with the
  resulting operands always includes @rhombus(sym), whatever
  the @rhombus(~aliases) and @rhombus(~exact) of the
  @rhombus(TextPrinter, ~class); when the result is
  @rhombus(#false), a program that needs the value to be
  symbolic has to express it some other way (such as with an
  @tt{.inst} directive and a @tt{.reloc} directive for the
  relocation).

  The text of @rhombus(sym) is printed as it is, so it must
  be whatever LLVM's assembler expects in that position,
  including any relocation operator (such as @tt{:lo12:} or
  @tt{:got_lo12:} for ELF, or the @tt{@"@"PAGE} and
  @tt{@"@"PAGEOFF} suffixes for Mach-O), except that the
  printers add a @tt{#} before it where LLVM wants one: in
  an @tt{add} or @tt{sub} (or @tt{adds} or @tt{subs}) with a
  shift, where LLVM's assembler requires it (as in @tt{add
  x0, x0, #:tprel_hi12:foo, lsl #12}), and in a @tt{movz},
  @tt{movn}, or @tt{movk}, as LLVM prints them. (A @tt{#}
  that @rhombus(sym) already starts with is left alone.) The
  @tt{#} appears only in the @rhombus(Notation, ~class), not
  in the result of @rhombus(symbolize).

  @examples(
    ~eval: aarch64_eval
    ~defn:
      // Prints an instruction with `text` as its relocatable
      // value, if it has one.
      class SymbolPrinter(text :: String):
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
      decode(0x90000000, SymbolPrinter("foo"))
      decode(0x91000000, SymbolPrinter(":lo12:foo"))
      decode(0xF9400001, SymbolPrinter(":got_lo12:foo"))
      decode(0x91400000, SymbolPrinter(":tprel_hi12:foo"))
      decode(0xD2A00000, SymbolPrinter(":abs_g1:foo"))
      decode(0x94000000, SymbolPrinter("_foo"))
      decode(0x94000010, SymbolPrinter(".+0x40"), ~address: 0x1000)
      decode(0xD65F03C0, SymbolPrinter("foo"))
  )
}
