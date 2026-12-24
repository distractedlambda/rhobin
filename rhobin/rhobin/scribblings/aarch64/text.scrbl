#lang rhombus/scribble/manual

@(import:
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

Text follows LLVM's syntax, as @tt{llvm-objdump -d} and
@tt{llvm-mc --disassemble} print it (in lowercase, with
immediates in hexadecimal except for bit positions, widths,
and counts), so that LLVM's assembler (@tt{llvm-mc}, with
every feature enabled) accepts it. Matching LLVM's text
exactly is not a goal, however; the text differs from LLVM's
in a few details, which all reassemble to the same word.
More specifically:
@itemlist(
  @item{System register names are in lowercase, hint numbers
  and some SVE immediates are in hexadecimal, and the bit
  number of a @tt{tbz} or @tt{tbnz} is in decimal.},

  @item{Register lists print without spaces inside their
  braces, and never as ranges (@tt{{z0.b, z1.b, z2.b, z3.b}}
  rather than @tt{{ z0.b - z3.b }}).},

  @item{Floating-point immediates print with eight decimal
  places (@tt{#0.50000000}), and shifted 8-bit SVE
  immediates print with their shift (@tt{#0x1, lsl #8})
  rather than folded into one number.},

  @item{The aliases of @tt{sys} (@tt{dc}, @tt{ic}, @tt{at},
  and @tt{tlbi}) come from a curated table of common
  operations, so some operations that LLVM names print as
  @tt{sys} instead. Likewise, some of the newest hints print
  as @tt{hint}.},

  @item{Some operands that LLVM leaves out when they have a
  default value are printed, such as the @tt{xzr} of
  @tt{ldff1b {z0.b}, p0/z, [x0, xzr]} and of @tt{irg x0, x1,
  xzr}, and the @tt{#0x0} of @tt{dcps1 #0x0}.},

  @item{@tt{sshll} and @tt{ushll} by zero print as their
  preferred aliases, @tt{sxtl} and @tt{uxtl} (as in the Arm
  Architecture Reference Manual and GNU tools), where LLVM
  prints the shift.})

An instruction whose @rhombus(Quirk, ~annot) is
@rhombus(#'unpredictable), and a word that does not encode
an instruction, always print as @tt{.inst} directives; every
other instruction prints in all four combinations of
@rhombus(~aliases) and @rhombus(~exact) as text that
@tt{llvm-mc} assembles to an equivalent word. With
@rhombus(~exact: #true), the word is the original one; with
@rhombus(~exact: #false), it is the original one unless the
instruction is @rhombus(#'noncanonical), in which case it is
the canonical encoding of the same instruction. (Apart from
ignored bits, A64's text is unambiguous, so @rhombus(~exact)
changes nothing else.)

There is one caveat: a PC-relative operand (a
@rhombus(Target, ~class)) prints as the absolute address
that it refers to, as @tt{llvm-objdump} prints it, but
@tt{llvm-mc} reads a bare number as the target of a branch,
@tt{adr}, @tt{adrp}, or literal load as an offset from the
instruction (for @tt{adrp}, from its page) instead. Text
therefore reassembles to the original word only if the
instruction was decoded at address @rhombus(0), where the
two coincide (modulo 2@superscript{64}, so that a backward
target such as @tt{0xfffffffffffffffc} is read as
@rhombus(-4)); at other addresses, a program that wants text
that reassembles should replace targets with labels or with
@tt{.}-relative expressions, using @rhombus(symbolize).

@doc(
  class TextPrinter(
    ~aliases: aliases :: Any.to_boolean = #true,
    ~exact: exact :: Any.to_boolean = #false,
    ~separator: separator :: String = " ",
  ):
    extends InstructionVisitor
    nonfinal
){
  A @tech(~key: "AArch64 visitor"){visitor} whose methods
  return the text of an instruction as a
  @rhombus(String, ~annot): that of the notation that a
  @rhombus(NotationPrinter, ~class) with the same
  @rhombus(aliases) and @rhombus(exact) returns, with the
  @rhombus(separator) after the mnemonic, as described for
  @rhombus(Notation.to_string).

  @examples(
    ~eval: aarch64_eval
    ~repl:
      decode(0x910003E0, TextPrinter())
      decode(0x910003E0, TextPrinter(~aliases: #false))
      decode(0x910003E0, TextPrinter(~separator: "\t"))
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
  A @tech(~key: "AArch64 visitor"){visitor} whose methods
  return the @rhombus(Notation, ~class) to print for an
  instruction.

  If @rhombus(aliases) is true, the mnemonic and operands
  are those of the instruction's preferred alias, as chosen
  by the conditions of the Arm Architecture Reference Manual
  (as LLVM applies them), if it has one; otherwise, they are
  the architectural mnemonic and the instruction's operands
  themselves. The aliases include @tt{mov} (for @tt{add},
  @tt{orr}, @tt{movz}, @tt{movn}, @tt{ins}, @tt{umov},
  @tt{dup}, @tt{sel}, @tt{mova}, and others), @tt{cmp},
  @tt{cmn}, @tt{tst}, @tt{neg}, @tt{mvn}, the shifts
  (@tt{lsl} and so on) and bitfield extractions and
  insertions (@tt{ubfx}, @tt{bfi}, ...), the extensions
  (@tt{uxtb}, @tt{sxtw}, ...), @tt{mul} and its relatives,
  @tt{cset} and its relatives, @tt{ret} (for @tt{ret x30}),
  the named hints (@tt{nop}, @tt{bti c}, @tt{paciasp}, ...),
  the aliases of @tt{sys} and @tt{sysl}, the LSE stores
  (@tt{stadd}, ...), @tt{smstart} and @tt{smstop}, and SVE's
  predicate moves and element counts; there is no @tt{bfc},
  however, since LLVM does not print it either.

  If @rhombus(exact) is true and the
  @rhombus(Quirk, ~annot) of an instruction is
  @rhombus(#'noncanonical), its notation is instead an
  @tt{.inst} directive with the instruction's word, as it
  always is for an instruction whose quirk is
  @rhombus(#'unpredictable) and for a word that does not
  encode an instruction.

  An alias must assemble to the same word as the instruction
  that it stands for, so choosing one never treats a
  @rhombus(Symbolic, ~class) operand as a known value; e.g.,
  an @tt{add x0, sp, #0} prints as @tt{mov x0, sp} only when
  its @tt{#0} is an @rhombus(Imm, ~class).

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def csinc = 0x1A9F17E0
      decode(csinc, NotationPrinter())
      decode(csinc, NotationPrinter(~aliases: #false))
  )
}

@doc(
  class Notation(
    mnemonic :: String,
    operands :: List.of(Operand) = [],
  )
  method (notation :: Notation).to_string(
    ~separator: separator :: String = " ",
  ) :: String
){
  The notation of an instruction: the @rhombus(mnemonic) to
  print (such as @rhombus("mov"), @rhombus("b.eq"), or
  @rhombus(".inst")) and the @rhombus(operands) to print
  after it. The operands are @rhombus(Operand, ~class)s,
  even those (such as the @tt{c} of @tt{bti c}, or the word
  of an @tt{.inst} directive) that are merely keywords of
  the notation, which are @rhombus(Name, ~class)s.

  The @rhombus(Notation.to_string) method produces the text
  of the notation: the @rhombus(mnemonic), followed by the
  @rhombus(separator) and the text of the
  @rhombus(operands), separated by commas, if there are any.
  A @rhombus(separator) of @rhombus("\t") gives the layout
  of @tt{llvm-objdump}.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def ldr :: Notation = decode(0xF8627820, NotationPrinter())
      ldr.to_string()
      ldr.to_string(~separator: "\t")
  )
}
