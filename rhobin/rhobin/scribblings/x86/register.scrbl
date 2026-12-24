#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/x86/register open
      rhombus open)

@(def x86_eval = make_rhombus_eval())

@examples(
  ~eval: x86_eval
  ~hidden:
    import rhobin/x86 open
)

@title(~tag: "x86-registers"){Registers}

@docmodule(~open, rhobin/x86/register)

@doc(
  class Register(
    name :: String,
    kind :: RegisterKind,
    number :: Int,
    size :: Int,
  )
  method (reg :: Register).to_string() :: String
  enum RegisterKind
  | gpr
  | gpr_high
  | segment
  | control
  | debug
  | x87
  | mmx
  | xmm
  | ymm
  | zmm
  | mask
  | ip
  | no_index
){
  A register, with its @rhombus(name) (as Intel syntax
  spells it, such as @rhombus("rax"), @rhombus("r8d"), or
  @rhombus("st(1)")), its @rhombus(kind), its
  @rhombus(number) as an instruction encodes it, and its
  @rhombus(size) in bits. The @rhombus(Register.to_string)
  method produces its @rhombus(name); as a value, a register
  prints with a @tt{%} in front, as in AT&T syntax, such as
  @tt{%rax}.

  The decoder produces one preallocated register for each
  name (so that decoding allocates none), but registers
  compare structurally with @rhombus(==) all the same. The
  kinds are:
  @itemlist(
    @item{@rhombus(#'gpr): a general-purpose register, of
    64, 32, 16, or 8 bits, numbered from 0 to 15 (such as
    @tt{rax}, @tt{r9d}, @tt{si}, or @tt{spl}), where an
    8-bit register numbered 4 through 7 is @tt{spl},
    @tt{bpl}, @tt{sil}, or @tt{dil};},

    @item{@rhombus(#'gpr_high): one of @tt{ah}, @tt{ch},
    @tt{dh}, and @tt{bh}, which are numbered 4 through 7, as
    an instruction without a REX prefix encodes them;},

    @item{@rhombus(#'segment): a segment register (@tt{es},
    @tt{cs}, @tt{ss}, @tt{ds}, @tt{fs}, or @tt{gs}, numbered
    0 through 5), of 16 bits;},

    @item{@rhombus(#'control) and @rhombus(#'debug): one of
    @tt{cr0} through @tt{cr15} or of @tt{dr0} through
    @tt{dr15};},

    @item{@rhombus(#'x87): one of the x87 stack registers,
    @tt{st(0)} through @tt{st(7)}, of 80 bits;},

    @item{@rhombus(#'mmx): one of @tt{mm0} through
    @tt{mm7};},

    @item{@rhombus(#'xmm), @rhombus(#'ymm), and
    @rhombus(#'zmm): a vector register of 128, 256, or 512
    bits, numbered from 0 to 31;},

    @item{@rhombus(#'mask): one of AVX-512's mask registers,
    @tt{k0} through @tt{k7};},

    @item{@rhombus(#'ip): the instruction pointer, @tt{rip}
    or @tt{eip}, as the base of a memory operand; and},

    @item{@rhombus(#'no_index): @tt{riz} or @tt{eiz}, the
    pseudo-register that stands for a SIB byte without an
    index, as the index of a memory operand.})

  @examples(
    ~eval: x86_eval
    ~repl:
      def r = register_by_name("r8d")
      r
      [r.kind, r.number, r.size]
      register_by_name("xmm17").number
      r == Register("r8d", #'gpr, 8, 32)
  )
}

@doc(
  fun register_by_name(name :: String) :: maybe(Register)
){
  Produces the register named @rhombus(name) (without a
  @tt{%}), such as @rhombus("rax") or @rhombus("st(1)"), or
  @rhombus(#false) if there is no such register.
}
