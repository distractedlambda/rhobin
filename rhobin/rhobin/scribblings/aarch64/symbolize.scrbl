#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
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

The @deftech{relocatable value} of an instruction is the
operand that a relocation would modify, or that holds a
PC-relative target. A disassembler that knows an object's
symbols and relocations can replace it with a
@rhombus(Symbolic, ~class) expression, as
@secref("aarch64-guide-symbols") shows.

An instruction has at most one relocatable value:

@table(
  [@elem{Instruction}, @elem{Relocatable value}],
  [@elem{a branch, including @tt{tbz}, @tt{cbz}, and the compare-and-branch instructions}, @elem{its @rhombus(Target, ~class)}],
  [@elem{@tt{adr} or @tt{adrp}}, @elem{its @rhombus(Target, ~class)}],
  [@elem{a literal load or prefetch}, @elem{its @rhombus(Target, ~class)}],
  [@elem{a PC-relative authentication (@tt{autiasppc} and the like)}, @elem{its @rhombus(Target, ~class)}],
  [@elem{@tt{add}, @tt{adds}, @tt{sub}, or @tt{subs} (immediate)}, @elem{its immediate}],
  [@elem{@tt{movz}, @tt{movn}, or @tt{movk}}, @elem{its immediate and shift}],
  [@elem{@tt{ldr}, @tt{str}, or @tt{prfm} with an unsigned immediate offset}, @elem{the offset of its @rhombus(MemOffset, ~class)}],
)

The last row includes the variants of @tt{ldr} and @tt{str}
for bytes, halfwords, and sign extension, and applies to
general-purpose and FP/SIMD registers alike.

@doc(
  fun symbolize(
    opcode :: Symbol,
    operands :: List.of(Operand),
    sym :: Symbolic,
    ~quirk: quirk :: maybe(Quirk) = #false
  ) :: maybe(List.of(Operand))
){
  Returns the @rhombus(operands) of an instruction with
  @rhombus(sym) in place of its @tech{relocatable value}, or
  @rhombus(#false) if it has none. The first two arguments
  and the @rhombus(quirk) are those that a visitor receives
  for @rhombus(InstructionVisitor.instruction).

  All other operands are kept, such as the shift of an
  @tt{add}. A @tt{movz}, @tt{movn}, or @tt{movk} loses its
  shift, however, since the relocation operator in
  @rhombus(sym) determines which part of the value the
  instruction moves.

  The result is also @rhombus(#false) if the instruction has
  a @rhombus(quirk), since it might then print as
  @tt{.inst}, without @rhombus(sym). The text of an
  instruction with the resulting operands thus always
  includes @rhombus(sym), whatever the @rhombus(~aliases)
  and @rhombus(~exact) of the @rhombus(TextPrinter, ~class).

  When the result is @rhombus(#false), a program that needs
  the value to be symbolic has to express it in some other
  way, such as with an @tt{.inst} directive and a
  @tt{.reloc} directive for the relocation.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      symbolize(#'bl, [Target(0x1000)], Symbolic("foo"))
      symbolize(
        #'movz,
        [Reg(#'x, 0), Imm(0), Shift(#'lsl, 16)],
        Symbolic(":abs_g1:foo"))
      symbolize(#'ret, [Reg(#'x, 30)], Symbolic("foo"))
  )
}
