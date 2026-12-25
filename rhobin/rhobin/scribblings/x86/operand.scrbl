#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/x86/decode open
      rhobin/x86/field open
      rhobin/x86/operand open
      rhobin/x86/register open
      rhobin/x86/text open
      rhobin/x86/visitor open
      rhombus open)

@(def x86_eval = make_rhombus_eval())

@examples(
  ~eval: x86_eval
  ~hidden:
    import rhobin/x86 open
)

@title(~tag: "x86-operands"){Operands}

@docmodule(~open, rhobin/x86/operand)

Operands are immutable, and compare structurally with
@rhombus(==).

An operand records what its text conveys, along with the
sizes that the text may leave implicit, but not how an
instruction encodes it. For instance, the same
@rhombus(Register, ~class) can come from any of an
instruction's register fields, and the same
@rhombus(Memory, ~class) from a ModRM byte with or without a
SIB byte.

@doc(
  annot.macro 'Operand'
){
  Matches an operand of an instruction: a
  @rhombus(Register, ~class), an
  @rhombus(Immediate, ~class), a @rhombus(Relative, ~class),
  a @rhombus(Memory, ~class), a @rhombus(Masked, ~class), or
  a @rhombus(Rounding, ~class).
}

The examples in this section use the following visitor,
which returns an instruction's operands:

@examples(
  ~eval: x86_eval
  ~defn:
    class OperandLister():
      extends InstructionVisitor
      override method instruction(address, bytes, mnemonic, operands, encoding):
        operands
)

@//=============================================================================
@section(~tag: "x86-values"){Immediates and Targets}

@doc(
  class Symbolic(text :: String)
){
  An expression in place of a number: an immediate, a
  displacement, or the target of a branch. The decoder never
  produces one; @rhombus(symbolize) puts it in an operand.

  It is printed as the @rhombus(text) itself, such as
  @rhombus("foo"), @rhombus("foo@PLT"), or
  @rhombus(".L1+8"), except for:
  @itemlist(
    @item{an immediate, which has a @tt{$} in front in AT&T
    syntax, and an @tt{offset} in Intel syntax (so that it
    is not taken for a memory operand); and},

    @item{the displacement of a RIP-relative memory operand,
    which is printed as @tt{foo(%rip)} or @tt{[rip +
    foo]}.})
}

@doc(
  class Immediate(value :: Int || Symbolic, size :: Int)
){
  An immediate operand. The @rhombus(size) is that of its
  field in bytes, or @rhombus(0) for the implicit count of 1
  of a shift, which is not printed.

  The @rhombus(value) is the number in the field, or a
  @rhombus(Symbolic, ~class). The number is sign-extended,
  except for an immediate that the instruction does not
  sign-extend, which is unsigned:
  @itemlist(
    @item{an 8-bit immediate such as a shift count, a port,
    or the abort code of @tt{xabort}; and},

    @item{the 16-bit immediates of @tt{ret} and @tt{lret},
    and both immediates of @tt{enter}, which the instruction
    zero-extends. LLVM shows these as negative when their
    top bits are set (as in @tt{retq $-1}), but its
    assembler accepts either.})

  A negative number is usually printed as such (as in
  @tt{$-0x8}). Like LLVM, however, the printer shows a 16-
  or 32-bit immediate as unsigned if it is as wide as the
  operand size of an instruction that has forms for other
  operand sizes.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\x83\xC0\xFF", OperandLister())
      decode(#"\xC2\xFF\xFF", OperandLister())
      decode(#"\xD1\xE0", OperandLister())
      decode(#"\x83\xE0\xF0", TextPrinter())
      decode(#"\x81\xE0\xF0\xFF\xFF\xFF", TextPrinter())
  )
}

@doc(
  class Relative(
    target :: Int.in(0, 0xFFFFFFFFFFFFFFFF) || Symbolic,
  )
){
  The target of a relative branch, as an absolute address or
  a @rhombus(Symbolic, ~class).

  The address is that of the end of the instruction plus the
  branch's offset, modulo 2@superscript{64} in 64-bit mode,
  or 2@superscript{32} in 32-bit mode. Like LLVM, the
  decoder does not truncate it to 16 bits for a branch with
  a 16-bit operand size.

  It is printed as the address in hexadecimal, without a
  @tt{$}, as @tt{llvm-objdump} prints it. Such text
  generally does not reassemble to the same bytes (see
  @secref("x86-text-branches")).
}

@//=============================================================================
@section(~tag: "x86-memory"){Memory Operands}

@doc(
  class Memory(
    ~segment: segment :: maybe(Register) = #false,
    ~base: base :: maybe(Register) = #false,
    ~index: index :: maybe(Register) = #false,
    ~scale: scale :: Int.in(1, 8) = 1,
    ~disp: disp :: Int || Symbolic = 0,
    ~size: size :: maybe(Int) = #false,
    ~broadcast: broadcast :: maybe(Int) = #false,
  )
){
  A memory operand, at the address @rhombus(base) +
  @rhombus(index) × @rhombus(scale) + @rhombus(disp) in the
  @rhombus(segment). For example, it is printed as
  @tt{%fs:-0x8(%rax,%rcx,4)} in AT&T syntax, or as @tt{dword
  ptr fs:[rax + 4*rcx - 0x8]} in Intel syntax for a
  @rhombus(size) of @rhombus(32).

  Its parts are the following, where @rhombus(#false) stands
  for one that is absent:
  @itemlist(
    @item{@rhombus(segment) is an explicit segment register:
    that of a segment-override prefix that applies to the
    operand, or the fixed @tt{%es} of a string instruction's
    destination.},

    @item{@rhombus(base) is a general-purpose register, or
    @tt{rip} or @tt{eip}. For a RIP-relative operand,
    @rhombus(disp) is relative to the end of the instruction
    (see @rhombus(rip_target)).},

    @item{@rhombus(index) is a general-purpose register, or
    a vector register in the VSIB addressing of gathers and
    scatters. It is @tt{riz} or @tt{eiz} for a SIB byte
    without an index, where the other fields do not imply
    it.},

    @item{@rhombus(scale) is 1, 2, 4, or 8.},

    @item{@rhombus(disp) is the displacement, or a
    @rhombus(Symbolic, ~class). With EVEX, it is the
    displacement after scaling. It is sign-extended, except
    for a memory offset of fewer than 64 bits (as of a
    @tt{mov} with @tt{0xA1} in 32-bit mode) and a 16-bit
    absolute address, which are unsigned.},

    @item{@rhombus(size) is the size of the access in bits.
    It is @rhombus(#false) if the operand has none (as for
    @tt{lea}), or if the size is not fixed. Intel syntax
    shows it, as @tt{byte ptr} through @tt{zmmword ptr},
    including @tt{fword ptr} for 48 bits and @tt{tbyte ptr}
    for 80.},

    @item{@rhombus(broadcast) is the number of elements of
    an EVEX broadcast (the @italic{n} of
    @tt{{1to@italic{n}}}). The @rhombus(size) is then that
    of one element.})

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\x48\x8B\x44\x24\x08", OperandLister())
      def gather = #"\x62\xF2\xFD\x49\x92\x04\xC8"
      decode(gather, TextPrinter())
      decode(gather, OperandLister())[1]
      def bcast = #"\x62\xF1\x7C\x58\x58\x00"
      decode(bcast, TextPrinter(~syntax: #'intel))
      decode(bcast, OperandLister())[2]
  )
}

@doc(
  method (mem :: Memory).with_segment(
    seg :: maybe(Register),
  ) :: Memory
  method (mem :: Memory).with_disp(
    d :: Int || Symbolic,
  ) :: Memory
  method (mem :: Memory).with_size(
    sz :: maybe(Int),
  ) :: Memory
){
  Returns a memory operand like @rhombus(mem), but with
  another segment, displacement, or size.
}

@//=============================================================================
@section(~tag: "x86-evex"){EVEX Operands}

@doc(
  class Masked(
    operand :: Register || Memory,
    mask :: Register,
    zeroing :: Boolean,
  )
){
  The first operand of an EVEX instruction (usually the
  destination), with a mask register. It is printed as
  @tt{%zmm0 {%k1} {z}} in AT&T syntax, and as @tt{zmm0 {k1}
  {z}} in Intel syntax.

  If @rhombus(zeroing) is true (as @tt{{z}} shows), the
  instruction sets the elements that the @rhombus(mask)
  excludes to zero. Otherwise, it leaves them unchanged.

  The decoder produces a masked operand only if the encoding
  has zeroing, or a mask other than @tt{k0}, which means no
  mask. With @tt{k0}, zeroing does nothing, and is not
  printed, since LLVM's assembler does not accept @tt{{z}}
  without a mask.
}

@doc(
  enum RoundingMode
  | rn_sae
  | rd_sae
  | ru_sae
  | rz_sae
  | sae
){
  The static rounding mode of an EVEX instruction, which
  also suppresses floating-point exceptions, or the
  suppression of exceptions alone:

  @table(
    [@elem{Mode}, @elem{Text}, @elem{Rounding}],
    [@rhombus(#'rn_sae), @tt{{rn-sae}}, @elem{to nearest, with ties to even}],
    [@rhombus(#'rd_sae), @tt{{rd-sae}}, @elem{down}],
    [@rhombus(#'ru_sae), @tt{{ru-sae}}, @elem{up}],
    [@rhombus(#'rz_sae), @tt{{rz-sae}}, @elem{toward zero}],
    [@rhombus(#'sae), @tt{{sae}}, @elem{not specified}],
  )
}

@doc(
  class Rounding(mode :: RoundingMode)
){
  A @rhombus(RoundingMode, ~annot) as an operand. It is
  where LLVM's Intel syntax puts it among the operands:
  after the sources, but before a trailing immediate. In
  AT&T syntax, where the order is reversed, it is printed
  before the sources.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\x62\xF1\x7C\x99\x58\xC1", OperandLister())
  )
}
