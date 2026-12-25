#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/aarch64/operand open
      rhobin/aarch64/register open
      rhobin/aarch64/symbolize open
      rhobin/aarch64/text open
      rhombus open:
        except: Name)

@(def aarch64_eval = make_rhombus_eval())

@examples(
  ~eval: aarch64_eval
  ~hidden:
    import rhobin/aarch64 open
)

@title(~tag: "aarch64-operands"){Operands}

@docmodule(~open, rhobin/aarch64/operand)

The operands of instructions, and of their notation, are
instances of the classes that this section and the next few
describe. Each class implements @rhombus(Operand, ~class),
and is immutable. Operands compare with @rhombus(==) by
their contents.

An operand records only what its text conveys, and not how
an instruction encodes it. The same @rhombus(Reg, ~class),
for instance, can come from any of an instruction's register
fields.

@doc(
  interface Operand
){
  An operand of an instruction, or of its notation.
}

@doc(
  method (op :: Operand).to_string() :: String
){
  Returns the operand's assembly text, as LLVM spells it.
}

@//=============================================================================
@section(~tag: "aarch64-operands-immediates"){Immediates}

@doc(
  class Imm(value :: Int, decimal :: Boolean = #false):
    implements Operand
){
  An integer immediate (@tt{#0x10} or @tt{#-0x8}).

  It prints in hexadecimal, unless @rhombus(decimal) is
  true. The decoder uses decimal where LLVM does, for bit
  positions, widths, counts, and the like (such as the
  @tt{#4, #8} of @tt{ubfx x0, x1, #4, #8}).

  Since @rhombus(decimal) only affects printing, it takes no
  part in @rhombus(==) or hashing.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      Imm(4, #true).to_string()
      Imm(4) == Imm(4, #true)
  )
}

@doc(
  class FImm(value :: Flonum):
    implements Operand
){
  A floating-point immediate, as of @tt{fmov}
  (@tt{#1.50000000}), or the zero of @tt{fcmp} (@tt{#0.0}).

  Any @rhombus(value) but zero prints with eight decimal
  places, as LLVM prints it. That is enough for every value
  that an instruction can encode.
}

@//=============================================================================
@section(~tag: "aarch64-operands-modifiers"){Shifts and Extensions}

A shift or extension modifies the operand before it.

@doc(
  enum ShiftKind
  | lsl
  | lsr
  | asr
  | ror
  | msl
){
  A kind of shift. The @rhombus(#'msl) kind is the
  ``shifting ones'' shift of Advanced SIMD's modified
  immediates.
}

@doc(
  class Shift(kind :: ShiftKind, amount :: Nat):
    implements Operand
){
  A shift of the preceding register or immediate (@tt{lsl
  #12}).
}

@doc(
  enum ExtendKind
  | uxtb
  | uxth
  | uxtw
  | uxtx
  | sxtb
  | sxth
  | sxtw
  | sxtx
  | lsl
){
  A kind of extension: by zeros (@tt{uxt}) or by the sign
  (@tt{sxt}), from 8 (@tt{b}), 16 (@tt{h}), 32 (@tt{w}), or
  64 (@tt{x}) bits.

  As an extension, @rhombus(#'lsl) is a spelling of
  @rhombus(#'uxtx), or of @rhombus(#'uxtw) in a 32-bit
  operation. The Arm Architecture Reference Manual prefers
  it when the stack pointer is involved, and so the decoder
  produces it in that case.
}

@doc(
  class Extend(
    kind :: ExtendKind,
    amount :: maybe(Nat) = #false,
  ):
    implements Operand
){
  An extension of the preceding register (@tt{uxtw}),
  followed by a left shift by the @rhombus(amount) unless it
  is @rhombus(#false) (@tt{sxtw #2}).

  An extension of kind @rhombus(#'lsl) requires an
  @rhombus(amount). The decoder leaves out one that would be
  @tt{lsl #0} entirely (as in @tt{add x0, sp, x1}).
}

@//=============================================================================
@section(~tag: "aarch64-operands-conditions"){Conditions}

@doc(
  class Cond(code :: Int.in(0, 15)):
    implements Operand
){
  A condition code, as of a conditional branch or select,
  which prints as its name:

  @table(
    [@elem{Code}, @elem{Name}, @elem{Holds after a comparison of integers if}],
    [@rhombus(0), @tt{eq}, @elem{equal}],
    [@rhombus(1), @tt{ne}, @elem{not equal}],
    [@rhombus(2), @tt{hs}, @elem{greater or equal (unsigned)}],
    [@rhombus(3), @tt{lo}, @elem{less (unsigned)}],
    [@rhombus(4), @tt{mi}, @elem{the difference is negative}],
    [@rhombus(5), @tt{pl}, @elem{the difference is positive or zero}],
    [@rhombus(6), @tt{vs}, @elem{the difference overflows (signed)}],
    [@rhombus(7), @tt{vc}, @elem{the difference does not overflow (signed)}],
    [@rhombus(8), @tt{hi}, @elem{greater (unsigned)}],
    [@rhombus(9), @tt{ls}, @elem{less or equal (unsigned)}],
    [@rhombus(10), @tt{ge}, @elem{greater or equal (signed)}],
    [@rhombus(11), @tt{lt}, @elem{less (signed)}],
    [@rhombus(12), @tt{gt}, @elem{greater (signed)}],
    [@rhombus(13), @tt{le}, @elem{less or equal (signed)}],
    [@rhombus(14), @tt{al}, @elem{always}],
    [@rhombus(15), @tt{nv}, @elem{always}],
  )

  As in LLVM, the names are @tt{hs} and @tt{lo} rather than
  @tt{cs} and @tt{cc}.
}

@doc(
  property (c :: Cond).name :: String
){
  The condition's name.
}

@doc(
  property (c :: Cond).inverse :: Cond
){
  The condition that holds exactly when @rhombus(c) does
  not. The exceptions are @tt{al} and @tt{nv}, which are
  each other's inverses, although both always hold.
}

@//=============================================================================
@section(~tag: "aarch64-operands-targets"){Targets, Expressions, and Keywords}

@doc(
  class Target(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
  ):
    implements Operand
){
  The absolute @rhombus(address) that a PC-relative operand
  refers to (@tt{0x1010}). For @tt{adrp}, it is the address
  of a 4 KiB page.

  The address is that of the instruction plus the operand's
  offset, modulo 2@superscript{64}, as the processor
  computes it. To get the offset back, subtract modulo
  2@superscript{64}, and take the result as a signed number.
  Otherwise, a target beyond one end of the address space
  seems to be near the other end.

  It prints in hexadecimal, without a @tt{#}, as in the
  output of @tt{llvm-objdump}. Such text reassembles only
  for an instruction at address @rhombus(0) (see
  @secref("aarch64-text-reassembly")).
}

@doc(
  class Symbolic(text :: String):
    implements Operand
){
  An expression in place of a number, which prints as the
  @rhombus(text) itself (@tt{foo}, @tt{:lo12:foo}, or
  @tt{.+8}). The number can be an immediate, a target, or an
  offset.

  The decoder never produces one, but a program can put one
  in place of an operand, with @rhombus(symbolize).
  @secref("aarch64-text-symbolic") describes what the text
  must be, and @secref("aarch64-text-aliases") how it
  affects aliases.
}

@doc(
  class Name(text :: String):
    implements Operand
){
  A keyword of a @rhombus(Notation, ~class), which prints as
  its @rhombus(text). It has no meaning as an operand of the
  instruction itself. Examples are:
  @itemlist(
    @item{the operation of an alias of @tt{sys} (the
    @tt{civac} of @tt{dc civac, x1});},

    @item{the target of @tt{bti};},

    @item{the @tt{csync} of @tt{psb csync}; and},

    @item{the word of an @tt{.inst} directive.})
}
