#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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

@title(~tag: "aarch64-text"){Printing}

@docmodule(~open, rhobin/aarch64/text)

The printers are @tech(~key: "AArch64 visitor"){visitors}
that return the text of an instruction, or the mnemonic and
operands that make it up.

@doc(
  class TextPrinter(
    ~aliases: aliases :: Any.to_boolean = #true,
    ~exact: exact :: Any.to_boolean = #false,
    ~separator: separator :: String = " ",
  ):
    extends InstructionVisitor
    nonfinal
){
  A visitor whose methods return the text of an instruction
  as a @rhombus(String, ~annot).

  @itemlist(
    @item{If @rhombus(aliases) is true, the text is that of
    the instruction's preferred alias, if it has one (see
    @secref("aarch64-text-aliases")). Otherwise, it has the
    architectural mnemonic and operands.},

    @item{If @rhombus(exact) is true, an instruction prints
    as an @tt{.inst} directive if its text would not
    assemble to the original word (see
    @secref("aarch64-text-reassembly")).},

    @item{The @rhombus(separator) comes between the mnemonic
    and the operands. The layout of @tt{llvm-objdump} has a
    @rhombus("\t") there.})

  @examples(
    ~eval: aarch64_eval
    ~repl:
      decode(0x910003E0, TextPrinter())
      decode(0x910003E0, TextPrinter(~aliases: #false))
      decode(0x910003E0, TextPrinter(~separator: "\t"))
  )
}

@//=============================================================================
@section(~tag: "aarch64-notation"){Notation}

@doc(
  class Notation(
    mnemonic :: String,
    operands :: List.of(Operand) = [],
  )
){
  The notation of an instruction: the @rhombus(mnemonic) to
  print (such as @rhombus("mov"), @rhombus("b.eq"), or
  @rhombus(".inst")) and the @rhombus(operands) to print
  after it.

  Some operands of a notation are merely keywords, such as
  the @tt{c} of @tt{bti c}, or the word of an @tt{.inst}
  directive. These are @rhombus(Name, ~class)s.
}

@doc(
  method (notation :: Notation).to_string(
    ~separator: separator :: String = " ",
  ) :: String
){
  Returns the text of the notation: the mnemonic, followed
  by the @rhombus(separator) and the text of the operands,
  separated by commas, if there are any.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def bti = Notation("bti", [Name("c")])
      bti.to_string()
      bti.to_string(~separator: "\t")
      Notation("ret").to_string(~separator: "\t")
  )
}

@doc(
  class NotationPrinter(
    ~aliases: aliases :: Any.to_boolean = #true,
    ~exact: exact :: Any.to_boolean = #false,
  ):
    extends InstructionVisitor
    nonfinal
){
  A visitor whose methods return the
  @rhombus(Notation, ~class) to print for an instruction.
  The arguments are as for @rhombus(TextPrinter, ~class),
  whose text is that of this notation.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      decode(0x1A9F17E0, NotationPrinter())
      decode(0x1A9F17E0, NotationPrinter(~aliases: #false))
  )
}

@//=============================================================================
@section(~tag: "aarch64-text-format"){Format}

The text follows LLVM's syntax, as @tt{llvm-objdump -d} and
@tt{llvm-mc -@""-disassemble} print it. It is in lowercase,
with immediates in hexadecimal, except for bit positions,
widths, and counts.

LLVM's assembler (@tt{llvm-mc}, with every feature enabled)
accepts the text, but it does not always match what LLVM
prints. It differs in a few details, none of which affects
the word that it assembles to:
@itemlist(
  @item{@bold{System register names} are in lowercase.},

  @item{@bold{Immediates.} Hint numbers and some SVE
  immediates are in hexadecimal, and the bit number of a
  @tt{tbz} or @tt{tbnz} is in decimal. Floating-point
  immediates have eight decimal places (@tt{#0.50000000}).
  Shifted 8-bit SVE immediates are written with their shift
  (@tt{#0x1, lsl #8}), rather than folded into one number.},

  @item{@bold{Register lists} have no spaces inside their
  braces, and are never written as ranges (@tt{{z0.b, z1.b,
  z2.b, z3.b}} rather than @tt{{ z0.b - z3.b }}).},

  @item{@bold{Default operands} that LLVM leaves out are
  written in some cases, such as the @tt{xzr} of @tt{ldff1b
  {z0.b}, p0/z, [x0, xzr]} and of @tt{irg x0, x1, xzr}, and
  the @tt{#0x0} of @tt{dcps1 #0x0}.},

  @item{@bold{Aliases.} Some operations that LLVM names
  print as @tt{sys} instead, since the aliases of @tt{sys}
  (@tt{dc}, @tt{ic}, @tt{at}, and @tt{tlbi}) come from a
  curated table of common ones. Likewise, some of the newest
  hints print as @tt{hint}. An @tt{sshll} or @tt{ushll} by
  zero prints as its preferred alias, @tt{sxtl} or @tt{uxtl}
  (as in the Arm Architecture Reference Manual and GNU
  tools), where LLVM prints the shift.})

@//=============================================================================
@section(~tag: "aarch64-text-aliases"){Aliases}

An instruction's preferred alias is chosen by the conditions
of the Arm Architecture Reference Manual, as LLVM applies
them. These are the aliases, other than some rare ones:

@table(
  [@elem{Alias}, @elem{Stands for}],
  [@tt{mov}, @elem{@tt{add} (with @tt{sp} and zero), @tt{orr}, @tt{movz}, @tt{movn}, @tt{ins}, @tt{umov}, @tt{dup}, @tt{sel}, @tt{mova}, and others}],
  [@elem{@tt{cmp}, @tt{cmn}, @tt{tst}}, @elem{@tt{subs}, @tt{adds}, or @tt{ands} that only sets the flags}],
  [@elem{@tt{neg}, @tt{negs}, @tt{ngc}, @tt{ngcs}}, @elem{@tt{sub}, @tt{subs}, @tt{sbc}, or @tt{sbcs} from zero}],
  [@tt{mvn}, @elem{@tt{orn} with the zero register, or the @tt{not} of a vector}],
  [@elem{@tt{lsl}, @tt{lsr}, @tt{asr}, @tt{ror}}, @elem{@tt{ubfm}, @tt{sbfm}, or @tt{extr}, or a shift by a register (@tt{lslv} and so on)}],
  [@elem{@tt{ubfx}, @tt{ubfiz}, @tt{sbfx}, @tt{sbfiz}, @tt{bfi}, @tt{bfxil}}, @elem{@tt{ubfm}, @tt{sbfm}, or @tt{bfm}}],
  [@elem{@tt{uxtb}, @tt{uxth}, @tt{sxtb}, @tt{sxth}, @tt{sxtw}}, @elem{@tt{ubfm} or @tt{sbfm}}],
  [@elem{@tt{uxtl}, @tt{sxtl}}, @elem{@tt{ushll} or @tt{sshll} by zero}],
  [@elem{@tt{mul}, @tt{mneg}, @tt{smull}, @tt{smnegl}, @tt{umull}, @tt{umnegl}}, @elem{@tt{madd}, @tt{msub}, and their widening forms, without an addend}],
  [@elem{@tt{cset}, @tt{csetm}, @tt{cinc}, @tt{cinv}, @tt{cneg}}, @elem{@tt{csinc}, @tt{csinv}, or @tt{csneg}}],
  [@elem{@tt{stadd}, @tt{stclr}, ...}, @elem{@tt{ldadd}, @tt{ldclr}, and other atomics whose result is discarded}],
  [@tt{ret}, @tt{ret x30}],
  [@elem{@tt{nop}, @tt{bti c}, @tt{paciasp}, ...}, @elem{the named operations of @tt{hint}}],
  [@elem{@tt{dc}, @tt{ic}, @tt{at}, @tt{tlbi}, ...}, @elem{the named operations of @tt{sys} and @tt{sysl}}],
  [@elem{@tt{smstart}, @tt{smstop}}, @elem{@tt{msr} (immediate) of SME's fields of @tt{PSTATE}}],
  [@elem{@tt{mov}, @tt{movs}, @tt{not}, @tt{nots}}, @elem{SVE's logical operations on predicates}],
  [@tt{fmov}, @elem{SVE's @tt{fcpy} and @tt{fdup}}],
)

With @rhombus(~aliases: #false), SVE's element counts, and
@tt{ptrue}, also print with the operands that they otherwise
leave out (such as the pattern @tt{all} and the multiplier
@tt{mul #1}).

There is no @tt{bfc}, since LLVM does not print it either.

An alias must assemble to the same word as the instruction
that it stands for, so choosing one never treats a
@rhombus(Symbolic, ~class) operand as a known value. For
example, @tt{add x0, sp, #0} prints as @tt{mov x0, sp} only
if its @tt{#0} is an @rhombus(Imm, ~class).

@//=============================================================================
@section(~tag: "aarch64-text-symbolic"){Symbolic Operands}

The text of a @rhombus(Symbolic, ~class) operand is printed
as it is, so it must be what LLVM's assembler expects in its
position. That includes any relocation operator, such as
@tt{:lo12:} or @tt{:got_lo12:} for ELF, or the suffix
@tt{@"@"PAGE} or @tt{@"@"PAGEOFF} for Mach-O.

The printers only add a @tt{#} before it (unless it starts
with one) where LLVM wants one:
@itemlist(
  @item{in an @tt{add}, @tt{adds}, @tt{sub}, or @tt{subs}
  with a shift, where LLVM's assembler requires it (as in
  @tt{add x0, x0, #:tprel_hi12:foo, lsl #12}); and},

  @item{in a @tt{movz}, @tt{movn}, or @tt{movk}, as LLVM
  prints them.})

@//=============================================================================
@section(~tag: "aarch64-text-reassembly"){Reassembling the Text}

What the text of a word assembles to, with @tt{llvm-mc},
depends on the word's @rhombus(Quirk, ~annot) and on whether
the printer is @rhombus(exact, ~datum), but not on whether
it shows aliases:

@table(
  [@elem{Word}, @elem{Text}, @elem{Assembles to}],
  [@elem{ordinary instruction}, @elem{the instruction}, @elem{the same word}],
  [@rhombus(#'noncanonical), @elem{the instruction}, @elem{the @tech{canonical encoding}}],
  [@elem{@rhombus(#'noncanonical), with @rhombus(~exact: #true)}, @tt{.inst}, @elem{the same word}],
  [@rhombus(#'unpredictable), @tt{.inst}, @elem{the same word}],
  [@elem{not an instruction}, @tt{.inst}, @elem{the same word}],
)

@examples(
  ~eval: aarch64_eval
  ~repl:
    def ldxr = 0xC8407C20
    decode(ldxr, TextPrinter())
    decode(ldxr, TextPrinter(~exact: #true))
    def unpredictable_ldp = 0xA9400020
    decode(unpredictable_ldp, TextPrinter())
)

This holds only for an instruction at address @rhombus(0) if
it has a PC-relative operand (a @rhombus(Target, ~class)).
Such an operand prints as an absolute address, as in the
output of @tt{llvm-objdump}. In contrast, @tt{llvm-mc} takes
a bare number to be an offset from the instruction, or from
its page for @tt{adrp}. The two coincide at address
@rhombus(0), modulo 2@superscript{64}: the target
@tt{0xfffffffffffffffc} is read as @rhombus(-4).

For text that reassembles at another address, replace
targets with labels or with @tt{.}-relative expressions,
using @rhombus(symbolize).
