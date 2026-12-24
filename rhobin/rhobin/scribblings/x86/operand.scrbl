#lang rhombus/scribble/manual

@(import:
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

The operands of instructions are represented by the classes
of this section and by @rhombus(Register, ~class)es, which
@rhombus(Operand, ~annot) brings together. Every operand is
immutable and compares structurally with @rhombus(==), and
an operand records only what its text conveys, along with
the sizes that the text may leave implicit, but not how an
instruction encodes it; the same @rhombus(Register, ~class),
for instance, can come from any of an instruction's register
fields, and the same @rhombus(Memory, ~class) from a ModRM
byte with or without a SIB byte.

@examples(
  ~eval: x86_eval
  ~defn:
    class OperandLister():
      extends InstructionVisitor
      override method instruction(address, bytes, mnemonic, operands, encoding):
        operands
  ~repl:
    decode(#"\x48\x8B\x44\x24\x08", OperandLister())
    decode(#"\x83\xC0\xFF", OperandLister())
)

@doc(
  annot.macro 'Operand'
){
  Matches an operand of an instruction: a
  @rhombus(Register, ~class), an
  @rhombus(Immediate, ~class), a @rhombus(Memory, ~class), a
  @rhombus(Masked, ~class), a @rhombus(Rounding, ~class), or
  a @rhombus(Relative, ~class).
}

@//=============================================================================
@section(~tag: "x86-values"){Immediates and Targets}

@doc(
  class Immediate(value :: Int || Symbolic, size :: Int)
){
  An immediate operand, whose @rhombus(value) is the number
  in its field or a @rhombus(Symbolic, ~class) from
  @rhombus(symbolize), and whose @rhombus(size) is the size
  of its field in bytes (or @rhombus(0) for the implicit 1
  of a shift, which is not printed). The number is
  sign-extended from the field, except for an immediate that
  the instruction does not sign-extend, which is unsigned:
  an 8-bit immediate such as a shift count, a port, or the
  abort code of @tt{xabort}, and the immediates that the
  instruction zero-extends (the 16-bit ones of @tt{ret} and
  @tt{lret}, and both of @tt{enter}). Unlike this library,
  LLVM shows the latter as negative when their top bits are
  set (as in @tt{retq $-1}), but its assembler accepts
  either.

  A negative value usually prints as such (such as
  @tt{$-0x8}), but like LLVM, the printer shows a 16- or
  32-bit immediate as unsigned if it is as wide as the
  operand size of an instruction that has forms for other
  operand sizes (as in @tt{andl $0xfffffff0, %eax}).
}

@doc(
  class Relative(
    target :: Int.in(0, 0xFFFFFFFFFFFFFFFF) || Symbolic,
  )
){
  The target of a relative branch, as an absolute address
  (i.e., the address of the end of the instruction plus its
  offset, modulo 2@superscript{64} in 64-bit mode or
  2@superscript{32} in 32-bit mode), or as a
  @rhombus(Symbolic, ~class) from @rhombus(symbolize). It
  prints as the address in hexadecimal, without a @tt{$}, as
  @tt{llvm-objdump} prints it; see @secref("x86-printing")
  for why such text does not generally reassemble to the
  same bytes. Like LLVM, the decoder does not truncate the
  target of a branch with a 16-bit operand size to 16 bits.
}

@doc(
  class Symbolic(text :: String)
){
  An expression in place of a number (an immediate, a
  displacement, or a branch target), which prints as the
  @rhombus(text) itself, such as @rhombus("foo"),
  @rhombus("foo@PLT"), or @rhombus(".L1+8"), except that a
  symbolic immediate has a @tt{$} in front in AT&T syntax
  and an @tt{offset} in front in Intel syntax (so that it is
  not taken for a memory operand). A symbolic displacement
  of a RIP-relative memory operand prints as @tt{foo(%rip)}
  or @tt{[rip + foo]}.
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
  A memory operand, at the address @rhombus(base) +
  @rhombus(index) × @rhombus(scale) + @rhombus(disp) in the
  @rhombus(segment), which prints as
  @tt{%fs:-0x8(%rax,%rcx,4)} in AT&T syntax and as @tt{dword
  ptr fs:[rax + 4*rcx - 0x8]} in Intel syntax (for a
  @rhombus(size) of @rhombus(32)). More specifically:
  @itemlist(
    @item{The @rhombus(segment) is an explicit segment
    register: that of a segment-override prefix that applies
    to the operand, or the fixed @tt{%es} of a string
    instruction's destination; otherwise, it is
    @rhombus(#false).},

    @item{The @rhombus(base) is a general-purpose register,
    @tt{rip} or @tt{eip} (for a RIP-relative operand, whose
    @rhombus(disp) is relative to the end of the
    instruction), or @rhombus(#false).},

    @item{The @rhombus(index) is a general-purpose register,
    @tt{riz} or @tt{eiz} (for a SIB byte without an index,
    where the other fields do not imply it), a vector
    register (for the VSIB addressing of gathers and
    scatters), or @rhombus(#false); and the @rhombus(scale)
    is 1, 2, 4, or 8.},

    @item{The @rhombus(disp) is the displacement,
    sign-extended (except for a memory offset of fewer than
    64 bits, as of a @tt{mov} with @tt{0xA1} in 32-bit mode,
    and a 16-bit absolute address, which are unsigned), or a
    @rhombus(Symbolic, ~class) from @rhombus(symbolize);
    with EVEX, it is the displacement after scaling.},

    @item{The @rhombus(size) is the size of the access in
    bits, which Intel syntax shows (as @tt{byte ptr} through
    @tt{zmmword ptr}, including @tt{fword ptr} for 48 bits
    and @tt{tbyte ptr} for 80), or @rhombus(#false) if the
    operand has none (as for @tt{lea}) or its size is not
    fixed.},

    @item{The @rhombus(broadcast) is the number of elements
    of an EVEX broadcast (the @italic{n} of
    @tt{{1to@italic{n}}}), in which case the @rhombus(size)
    is that of one element, or @rhombus(#false).})

  The @rhombus(Memory.with_segment),
  @rhombus(Memory.with_disp), and @rhombus(Memory.with_size)
  methods produce a memory operand like @rhombus(mem), but
  with the given @rhombus(segment), @rhombus(disp), or
  @rhombus(size), respectively.

  @examples(
    ~eval: x86_eval
    ~repl:
      def gather = #"\x62\xF2\xFD\x49\x92\x04\xC8"
      decode(gather, TextPrinter())
      decode(gather, OperandLister())[1]
      def bcast = #"\x62\xF1\x7C\x58\x58\x00"
      decode(bcast, TextPrinter(~syntax: #'intel))
      decode(bcast, OperandLister())[2]
  )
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
  The first operand (usually the destination) of an EVEX
  instruction, @rhombus(operand), with a @rhombus(mask)
  register, and whether the instruction sets the elements
  that the mask excludes to zero (if @rhombus(zeroing) is
  true, as @tt{{z}} shows) or leaves them unchanged (if it
  is false). It prints as @tt{%zmm0 {%k1} {z}} in AT&T
  syntax and as @tt{zmm0 {k1} {z}} in Intel syntax.

  The decoder produces a masked operand only for an
  instruction whose encoding has a mask (i.e., one other
  than @tt{k0}, which means no mask) or zeroing; with
  @tt{k0}, zeroing does nothing, and is not printed (since
  LLVM's assembler does not accept @tt{{z}} without a mask).
}

@doc(
  class Rounding(mode :: RoundingMode)
  enum RoundingMode
  | rn_sae
  | rd_sae
  | ru_sae
  | rz_sae
  | sae
){
  The static rounding mode of an EVEX instruction (which
  also suppresses floating-point exceptions), or the
  suppression of exceptions alone (@rhombus(#'sae)), which
  print as @tt{{rn-sae}}, @tt{{rd-sae}}, @tt{{ru-sae}},
  @tt{{rz-sae}}, and @tt{{sae}}. It appears among the
  operands where LLVM's Intel syntax puts it (e.g., after
  the sources, but before a trailing immediate), and so in
  AT&T syntax, where the order is reversed, before them.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\x62\xF1\x7C\x99\x58\xC1", OperandLister())
  )
}
