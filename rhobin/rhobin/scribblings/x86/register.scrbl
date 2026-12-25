#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
    meta_label:
      rhobin/x86/operand open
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
  A kind of register:

  @table(
    [@elem{Kind}, @elem{Registers}, @elem{Numbers}, @elem{Bits}],
    [@rhombus(#'gpr), @elem{general-purpose, such as @tt{rax}, @tt{r9d}, @tt{si}, or @tt{spl}}, @elem{0 to 15}, @elem{64, 32, 16, or 8}],
    [@rhombus(#'gpr_high), @elem{@tt{ah}, @tt{ch}, @tt{dh}, and @tt{bh}}, @elem{4 to 7}, @elem{8}],
    [@rhombus(#'segment), @elem{@tt{es}, @tt{cs}, @tt{ss}, @tt{ds}, @tt{fs}, and @tt{gs}}, @elem{0 to 5}, @elem{16}],
    [@rhombus(#'control), @elem{@tt{cr0} through @tt{cr15}}, @elem{0 to 15}, @elem{64}],
    [@rhombus(#'debug), @elem{@tt{dr0} through @tt{dr15}}, @elem{0 to 15}, @elem{64}],
    [@rhombus(#'x87), @elem{@tt{st(0)} through @tt{st(7)}, the x87 stack}, @elem{0 to 7}, @elem{80}],
    [@rhombus(#'mmx), @elem{@tt{mm0} through @tt{mm7}}, @elem{0 to 7}, @elem{64}],
    [@rhombus(#'xmm), @elem{@tt{xmm0} through @tt{xmm31}}, @elem{0 to 31}, @elem{128}],
    [@rhombus(#'ymm), @elem{@tt{ymm0} through @tt{ymm31}}, @elem{0 to 31}, @elem{256}],
    [@rhombus(#'zmm), @elem{@tt{zmm0} through @tt{zmm31}}, @elem{0 to 31}, @elem{512}],
    [@rhombus(#'mask), @elem{@tt{k0} through @tt{k7}, AVX-512's mask registers}, @elem{0 to 7}, @elem{64}],
    [@rhombus(#'ip), @elem{@tt{rip} and @tt{eip}, the instruction pointer}, @elem{0}, @elem{64 or 32}],
    [@rhombus(#'no_index), @elem{@tt{riz} and @tt{eiz}}, @elem{4}, @elem{64 or 32}],
  )

  An 8-bit register numbered 4 through 7 is @tt{spl},
  @tt{bpl}, @tt{sil}, or @tt{dil} if its kind is
  @rhombus(#'gpr). The registers of the kind
  @rhombus(#'gpr_high) have the same numbers, as an
  instruction without a REX prefix encodes them.

  The last two kinds occur only in a
  @rhombus(Memory, ~class): the instruction pointer as its
  base, and @tt{riz} or @tt{eiz}, a pseudo-register that
  stands for a SIB byte without an index, as its index.
}

@doc(
  class Register(
    name :: String,
    kind :: RegisterKind,
    number :: Int,
    size :: Int,
  )
){
  A register:
  @itemlist(
    @item{@rhombus(name) is its name as Intel syntax spells
    it, such as @rhombus("rax"), @rhombus("r8d"), or
    @rhombus("st(1)").},

    @item{@rhombus(kind) is its kind, which determines the
    others' ranges, as in the table above.},

    @item{@rhombus(number) is its number, as an instruction
    encodes it.},

    @item{@rhombus(size) is its size in bits.})

  As a value, a register prints with a @tt{%} in front, as
  in AT&T syntax.

  The decoder produces one preallocated register for each
  name, so decoding allocates none. Registers nevertheless
  compare structurally with @rhombus(==).

  @examples(
    ~eval: x86_eval
    ~repl:
      def r = register_by_name("r8d")
      r
      [r.kind, r.number, r.size]
      r == Register("r8d", #'gpr, 8, 32)
  )
}

@doc(
  method (reg :: Register).to_string() :: String
){
  Returns the register's name, without a @tt{%}.
}

@doc(
  fun register_by_name(name :: String) :: maybe(Register)
){
  Returns the register with the @rhombus(name), which has no
  @tt{%}, or @rhombus(#false) if there is no such register.

  @examples(
    ~eval: x86_eval
    ~repl:
      register_by_name("st(1)")
      register_by_name("%rax")
  )
}
