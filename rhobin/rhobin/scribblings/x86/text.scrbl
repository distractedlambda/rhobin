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

@title(~tag: "x86-printing"){Printing}

@docmodule(~open, rhobin/x86/text)

The printers are @tech(~key: "x86 visitor"){visitors} that
return the text of an instruction
(@rhombus(TextPrinter, ~class)), or its
@rhombus(Notation, ~class)
(@rhombus(NotationPrinter, ~class)): the prefixes, mnemonic,
and operands to print, in AT&T or Intel syntax, after
choosing the mnemonic's suffix, the order of the operands,
and which prefixes to show.

Text follows LLVM's syntax, as @tt{llvm-objdump -d} and
@tt{llvm-mc --disassemble} print it (with or without @tt{-M
intel}), so that LLVM's assembler (@tt{llvm-mc}) accepts it.
In AT&T syntax (the default), the operands are in reverse
order, registers have a @tt{%} and immediates a @tt{$}, and
the mnemonic has the size suffix that LLVM gives it (as in
@tt{movl}, @tt{callq}, or @tt{vcvtpd2psx}); in Intel syntax,
the text is in LLVM's dialect of Intel syntax, which LLVM's
assembler accepts after @tt{.intel_syntax noprefix} (with
memory sizes such as @tt{dword ptr}, and a symbolic
immediate as @tt{offset sym}). Numbers are in hexadecimal,
and a relative branch target is the absolute address that it
refers to, as @tt{llvm-objdump} prints it.

@examples(
  ~eval: x86_eval
  ~repl:
    def att = TextPrinter()
    def intel = TextPrinter(~syntax: #'intel)
    decode(#"\x62\xF1\x7C\x99\x58\xC1", att)
    decode(#"\x62\xF1\x7C\x99\x58\xC1", intel)
    decode(#"\xF3\x48\xA5", att)
    decode(#"\xF3\x48\xA5", intel)
)

Matching LLVM's text exactly is not a goal, however; the
text differs from LLVM's where LLVM's own text would not
assemble to an equivalent instruction. In Intel syntax, for
instance, where nothing would show that an instruction's
operand size is 16 bits (as for @tt{ret} with @tt{0x66}, or
a @tt{push} of a segment register), the text has a separate
@tt{data16} prefix and the 32-bit form; @tt{pushf} and
@tt{popf} with @tt{0x66} are @tt{pushfw} and @tt{popfw}; a
32-bit far @tt{jmp} through memory is @tt{jmp fword ptr}
(where LLVM's @tt{jmp} would assemble as a near jump). In
either syntax, an EVEX zeroing without a mask (which does
nothing, and which LLVM prints as @tt{{%k0} {z}}, which it
cannot assemble) is not shown at all.

An instruction prints in one of two modes, as selected by
the @rhombus(~exact) argument of
@rhombus(TextPrinter, ~class) and
@rhombus(NotationPrinter, ~class):
@itemlist(
  @item{In the @deftech{natural} mode (the default), the
  text is the readable form of the instruction, with only
  those prefixes that may matter (@tt{lock}, @tt{notrack},
  @tt{rep} and @tt{repne} where they are not part of the
  opcode, or are the @tt{xrelease} and @tt{xacquire} hints
  of an instruction with @tt{lock}, and an address-size
  prefix that the instruction does not use, as @tt{addr32}),
  and with LLVM's @tt{{vex}} or @tt{{evex}} where LLVM
  prints them, to tell a VEX and an EVEX instruction with
  the same mnemonic and operands apart (as for AVX-VNNI).
  LLVM's assembler turns it into an equivalent instruction
  (the same mnemonic and operands), but not necessarily the
  same bytes; prefixes that do nothing (such as a segment
  override on a branch, or a REX prefix with no effect) are
  left out, for instance, and an assembler picks the
  shortest form of an instruction that has several.},

  @item{In the @deftech{exact} mode, the text is such that
  LLVM's assembler turns it into exactly the original bytes,
  if possible. Starting from the @tech{natural} text, the
  printer adds whatever LLVM needs in order to pick the
  original encoding, and falls back to a @tt{.byte}
  directive (with the instruction's bytes) when nothing
  would. In AT&T and Intel syntax alike, the additions are:
  @itemlist(
    @item{LLVM's pseudo-prefixes: @tt{{disp8}} for an 8-bit
    displacement of zero (which LLVM would leave out),
    @tt{{disp32}} for a 32-bit displacement that would fit
    in 8 bits (with EVEX, after scaling) and for a branch
    with a 32-bit offset that would fit in 8 bits,
    @tt{{vex3}} for a three-byte VEX prefix where LLVM would
    use a two-byte one (or swap the operands of a
    commutative instruction to make that possible),
    @tt{{evex}} for every EVEX instruction (since LLVM would
    use VEX where it can), and @tt{{rex}} for a REX prefix
    with no bits set (@tt{0x40}) that the instruction does
    not need;},

    @item{the @tt{.s} suffix (as in @tt{movl.s}) of a
    register-to-register form whose operands are encoded in
    the reverse of the direction that LLVM picks by default;
    and},

    @item{separate prefix statements before the instruction,
    for prefixes that the instruction does not imply, or
    that it does not have in the order in which LLVM's
    assembler would emit them: the segment names (@tt{cs},
    @tt{ds}, and so on), @tt{data16}, @tt{addr32} (or
    @tt{addr16} in 32-bit mode), @tt{lock;}, @tt{rep;},
    @tt{repne;}, @tt{rex64}, and @tt{.byte} for other REX
    prefixes (as in @tt{.byte 0x44;}). Where it helps, an
    operand-size prefix is also printed separately, with the
    instruction printed at its default operand size, as for
    the multi-byte @tt{nop}s that LLVM emits as padding but
    cannot assemble as instructions.})})

@examples(
  ~eval: x86_eval
  ~defn:
    fun both(bstr :: Bytes):
      [decode(bstr, TextPrinter()), decode(bstr, TextPrinter(~exact: #true))]
  ~repl:
    both(#"\x8B\x40\x00")
    both(#"\x8B\x80\x10\x00\x00\x00")
    both(#"\x8B\xC1")
    both(#"\x40\x90")
    both(#"\xC4\xE1\x79\x58\xC1")
    both(#"\x26\xF3\x90")
    both(#"\x66\x66\x2E\x0F\x1F\x84\x00\x00\x00\x00\x00")
    both(#"\x81\xC0\x10\x00\x00\x00")
)

An encoding prints as @tt{.byte} in the @tech{exact} mode
when LLVM's assembler cannot be made to produce it; that is,
when no text leads LLVM to choose it among the encodings of
the same instruction. The cases are numerous but rare (none
occur in the compiler output that this library is tested
against), and they include: a form whose immediate is 16 or
32 bits wide but whose value would fit in a sign-extended
8-bit immediate (as in the last example above), a form that
has a shorter alternative with the accumulator, @tt{int $3}
(rather than @tt{int3}), a shift by an immediate 1, the
forms of @tt{xchg} that have a one-byte alternative, the
reversed register-to-register forms that @tt{.s} cannot
select, the aliases of opcodes that LLVM never emits (such
as @tt{0x82} in 32-bit mode, and the two-byte @tt{inc} and
@tt{dec} of a register there), a REX prefix that sets bits
which the instruction ignores along with bits that it uses
(or along with prefixes that the instruction implies), a VEX
or EVEX prefix with W, R, X, B, or L set where they have no
effect, or with other ignored bits set, EVEX's @tt{L'L} with
@tt{{sae}}, an EVEX zeroing without a mask, 16-bit relative
branches, several uses of 16-bit addressing (for which LLVM
ignores @tt{{disp8}} and @tt{{disp32}}), and in Intel
syntax, a few instructions whose operand size Intel syntax
cannot express (such as @tt{push} of a 16-bit immediate, and
the @tt{push} and @tt{pop} of @tt{fs} and @tt{gs} in 64-bit
mode). Bytes that do not decode always print as @tt{.byte}.

There is one caveat, which applies in both modes: a relative
branch target prints as the absolute address that it refers
to, and LLVM's assembler reads such a number as an absolute
address, which it cannot resolve in an object file, so it
assembles the branch in its 4-byte form with a relocation
against that address. A client that wants text that
reassembles to the original bytes should therefore replace
targets with labels or with expressions relative to a label
(such as @tt{.L1+5}), using @rhombus(symbolize); see
@secref("x86-symbolization").

@doc(
  class TextPrinter():
    extends InstructionVisitor
    nonfinal
    constructor (
      ~syntax: syntax :: Any.of(#'att, #'intel) = #'att,
      ~aliases: aliases :: Any.to_boolean = #true,
      ~exact: exact :: Any.to_boolean = #false,
      ~separator: separator :: String = " ",
    )
){
  A visitor whose methods return the text of what they
  visit, as a @rhombus(String, ~annot): in AT&T syntax (if
  @rhombus(syntax) is @rhombus(#'att)) or Intel syntax (if
  it is @rhombus(#'intel)), and in the @tech{exact} mode if
  @rhombus(exact) is true, and in the @tech{natural} mode
  otherwise. The text of bytes that do not decode is a
  @tt{.byte} directive, which reassembles to exactly those
  bytes.

  If @rhombus(aliases) is true, the predicate aliases of the
  SSE and AVX comparisons apply: a @tt{cmpps}, @tt{cmppd},
  @tt{cmpss}, or @tt{cmpsd} with a predicate below 8, or a
  @tt{vcmpps}, @tt{vcmppd}, @tt{vcmpss}, or @tt{vcmpsd} with
  a predicate below 32, prints with the predicate in its
  mnemonic instead of as an immediate (as in @tt{cmpltps}
  for @tt{cmpps} with @tt{$0x1}), as LLVM prints it. Since
  LLVM's assembler does not recognize these aliases after a
  @tt{lock}, @tt{notrack}, @tt{rep}, or @tt{repne} prefix,
  they do not apply to an instruction with one, either.
  These are the only aliases; x86 text otherwise has one
  mnemonic for each instruction, and @rhombus(aliases)
  changes nothing else.

  The @rhombus(separator) goes between the mnemonic and the
  operands, as in @rhombus(Notation.to_string).

  A printer has no state, so it can print any number of
  instructions, and in any order. A visitor that needs an
  instruction's text among other things can call the methods
  of a printer itself.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\x0F\xC2\xC1\x01", TextPrinter())
      decode(#"\x0F\xC2\xC1\x01", TextPrinter(~aliases: #false))
      decode(#"\x0F\x04", TextPrinter())
      TextPrinter().unknown(0, #"\x0F\x04")
  )
}

@doc(
  class NotationPrinter():
    extends InstructionVisitor
    nonfinal
    constructor (
      ~syntax: syntax :: Any.of(#'att, #'intel) = #'att,
      ~aliases: aliases :: Any.to_boolean = #true,
      ~exact: exact :: Any.to_boolean = #false,
    )
){
  A visitor whose methods return the
  @rhombus(Notation, ~class) of what they visit, of which a
  @rhombus(TextPrinter, ~class) with the same arguments
  returns the text.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\x0F\xC2\xC1\x01", NotationPrinter())
      decode(#"\x0F\xC2\xC1\x01", NotationPrinter(~aliases: #false))
      decode(#"\x0F\xC2\xC1\x01", NotationPrinter(~syntax: #'intel))
  )
}

@doc(
  class Notation(
    ~style: style :: Any.of(#'att, #'intel) = #'att,
    ~prefixes: prefixes :: List.of(String) = [],
    ~mnemonic: mnemonic :: String,
    ~operands: operands :: List = [],
  )
  method (notation :: Notation).to_string(
    ~separator: separator :: String = " ",
  ) :: String
){
  The notation of an instruction, in AT&T or Intel syntax
  (as given by @rhombus(style)): the @rhombus(prefixes) to
  print before the mnemonic, the @rhombus(mnemonic) itself
  (such as @rhombus("movl"), @rhombus("mov"), or
  @rhombus(".byte")), and the @rhombus(operands) to print
  after it, in the order in which they are printed.

  The @rhombus(prefixes) are prefix mnemonics (such as
  @rhombus("lock") and @rhombus("rep")), separate prefix
  statements (such as @rhombus("data16"), @rhombus("rex64"),
  @rhombus("lock;"), or @rhombus(".byte 0x44;")), and LLVM's
  pseudo-prefixes (such as @rhombus("{disp32}")), as
  described in @secref("x86-printing"). The
  @rhombus(operands) are @rhombus(Operand, ~annot)s, except
  that an @rhombus(Indirect, ~class) marks the operand of an
  indirect branch, a @rhombus(Literal, ~class) stands for
  text that has no operand of its own (such as the @tt{%st}
  that LLVM shows for the implicit top of the x87 stack),
  and plain integers are the bytes of a @tt{.byte}
  directive.

  The @rhombus(Notation.to_string) method produces the text
  of the notation: the @rhombus(prefixes), each followed by
  a space; then the @rhombus(mnemonic); and then the
  @rhombus(separator) and the text of the
  @rhombus(operands), separated by commas, if there are any.
  With a tab as the @rhombus(separator), this is the layout
  of @tt{llvm-objdump}.

  @examples(
    ~eval: x86_eval
    ~repl:
      def notation = decode(#"\xF0\x48\x0F\xC1\x07", NotationPrinter())
      notation.prefixes
      notation.mnemonic
      notation.operands
      notation.to_string()
      notation.to_string(~separator: "\t")
  )
}

@doc(
  class Indirect(operand :: Operand)
){
  The @rhombus(operand) of an indirect branch in a notation,
  which AT&T syntax marks with a @tt{*} (as in @tt{callq
  *%rax} or @tt{jmpq *0x8(%rax)}), and which Intel syntax
  prints as it is.
}

@doc(
  class Literal(text :: String)
){
  An operand of a notation that prints as the @rhombus(text)
  itself, in either syntax. The printer uses it for the
  @tt{%st} (or @tt{st}, in Intel syntax) that LLVM shows for
  the implicit top of the x87 stack, in place of the
  register @tt{%st(0)}, which the instruction's operands
  have.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\xDB\xE9", NotationPrinter()).operands
  )
}
