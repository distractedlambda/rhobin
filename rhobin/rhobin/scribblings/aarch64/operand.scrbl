#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/operand open
      rhobin/aarch64/register open
      rhobin/aarch64/symbolize open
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

The operands of instructions (and of their notation) are
represented by the classes that this section and the next
few describe, each of which implements
@rhombus(Operand, ~class). Every operand is immutable and
compares structurally with @rhombus(==), and the
@rhombus(Operand.to_string) method of each produces its
text, as LLVM spells it.

An operand records only what its text conveys, and not how
an instruction encodes it; the same @rhombus(Reg, ~class),
for instance, can come from any of an instruction's register
fields. An @rhombus(Imm, ~class) records a little more than
its value, however, so as to print it as LLVM does (namely,
@rhombus(Imm.decimal)), but that hint takes no part in
@rhombus(==).

@doc(
  interface Operand
  method (op :: Operand).to_string() :: String
){
  An operand of an instruction, or of its notation, whose
  @rhombus(Operand.to_string) method produces its assembly
  text.
}

@doc(
  class Imm(value :: Int, decimal :: Boolean = #false):
    implements Operand
){
  An integer immediate, which prints in hexadecimal (such as
  @tt{#0x10} or @tt{#-0x8}), or in decimal if
  @rhombus(decimal) is true, as LLVM prints bit positions,
  widths, counts, and the like (such as the @tt{#4, #8} of
  @tt{ubfx x0, x1, #4, #8}).

  Since @rhombus(decimal) only affects printing, it is
  ignored by @rhombus(==) (and hashing); an immediate is
  equal to another with the same @rhombus(value), however
  either prints.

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
  A floating-point immediate, as of @tt{fmov} (or the zero
  of @tt{fcmp}), which prints with eight decimal places
  (such as @tt{#1.50000000}), as LLVM prints it, except for
  zero, which prints as @tt{#0.0}. Eight places suffice for
  every value that an instruction can encode.
}

@doc(
  class Shift(kind :: ShiftKind, amount :: Nat):
    implements Operand
  enum ShiftKind
  | lsl
  | lsr
  | asr
  | ror
  | msl
){
  A shift of the preceding operand (a register or an
  immediate), such as @tt{lsl #12}; the @rhombus(#'msl) kind
  is the ``shifting ones'' shift of Advanced SIMD's modified
  immediates.
}

@doc(
  class Extend(
    kind :: ExtendKind,
    amount :: maybe(Nat) = #false,
  ):
    implements Operand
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
  An extension of the preceding register operand, followed
  by a left shift by @rhombus(amount) unless it is
  @rhombus(#false), such as @tt{sxtw #2} or @tt{uxtw}.

  As an extension, @rhombus(#'lsl) is a spelling of
  @rhombus(#'uxtx) (or of @rhombus(#'uxtw), in a 32-bit
  operation) that the Arm Architecture Reference Manual
  prefers when the stack pointer is involved, and it
  requires an @rhombus(amount); the decoder produces it in
  that case, as the manual specifies, and leaves out an
  extension that would be @tt{lsl #0} entirely (as in
  @tt{add x0, sp, x1}).
}

@doc(
  class Cond(code :: Int.in(0, 15)):
    implements Operand
  property (c :: Cond).name :: String
  property (c :: Cond).inverse :: Cond
){
  A condition code, as of a conditional branch or select,
  which prints as its name: @tt{eq}, @tt{ne}, @tt{hs},
  @tt{lo}, @tt{mi}, @tt{pl}, @tt{vs}, @tt{vc}, @tt{hi},
  @tt{ls}, @tt{ge}, @tt{lt}, @tt{gt}, @tt{le}, @tt{al}, or
  @tt{nv} (by @rhombus(code), and as LLVM names them, with
  @tt{hs} and @tt{lo} rather than @tt{cs} and @tt{cc}).

  The @rhombus(Cond.name) property is the condition's name,
  and the @rhombus(Cond.inverse) property is the condition
  that holds exactly when @rhombus(c) does not, except that
  the inverse of @tt{al} is @tt{nv} and vice versa (both of
  which always hold).
}

@doc(
  class Target(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
  ):
    implements Operand
){
  The absolute @rhombus(address) that a PC-relative operand
  refers to (i.e., the address of the instruction plus its
  offset, modulo 2@superscript{64}, as the processor
  computes it), or for @tt{adrp}, the address of the 4 KiB
  page that it refers to. It prints as the address in
  hexadecimal, without a @tt{#}, as @tt{llvm-objdump} prints
  it; see @secref("aarch64-text") for why such text
  reassembles only for an instruction at address
  @rhombus(0).

  A client that wants the offset from the instruction
  instead can compute it modulo 2@superscript{64}, as a
  signed number, so that a target beyond either end of the
  address space is not mistaken for one near the other end.
}

@doc(
  class Symbolic(text :: String):
    implements Operand
){
  An expression in place of a number (an immediate, a
  target, or an offset), which prints as the @rhombus(text)
  itself, such as @rhombus("foo"), @rhombus(":lo12:foo"), or
  @rhombus(".+8"). In the notation of an instruction, it can
  get a @tt{#} in front, as described for
  @rhombus(symbolize).

  The printers treat a symbolic value as unknown; that is,
  no alias is chosen whose conditions depend on a value that
  a @rhombus(Symbolic, ~class) stands for.
}

@doc(
  class Name(text :: String):
    implements Operand
){
  A keyword of the notation that has no meaning as an
  operand of the instruction itself, which prints as its
  @rhombus(text); examples include the operations of the
  aliases of @tt{sys} (the @tt{civac} of @tt{dc civac, x1}),
  the target of @tt{bti}, the @tt{csync} of @tt{psb csync},
  and the word of an @tt{.inst} directive.
}
