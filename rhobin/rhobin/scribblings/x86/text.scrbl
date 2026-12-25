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
  A @tech(~key: "x86 visitor"){visitor} whose methods return
  the text of what they visit, as a
  @rhombus(String, ~annot). The text of bytes that do not
  decode is a @tt{.byte} directive, which reassembles to
  exactly those bytes.

  The arguments are:
  @itemlist(
    @item{@rhombus(syntax) is AT&T syntax (@rhombus(#'att))
    or Intel syntax (@rhombus(#'intel)); see
    @secref("x86-text-syntax").},

    @item{@rhombus(aliases) says whether to use predicate
    aliases, as described below.},

    @item{@rhombus(exact) selects the @tech{exact} mode if
    it is true, and the @tech{natural} mode otherwise; see
    @secref("x86-text-modes").},

    @item{@rhombus(separator) goes between the mnemonic and
    the operands, as in @rhombus(Notation.to_string).})

  A @deftech{predicate alias} is a mnemonic for an SSE or
  AVX comparison that includes the comparison's predicate,
  which is then not printed as an immediate. For example,
  @tt{cmpltps} stands for @tt{cmpps} with @tt{$0x1}. Like
  LLVM, the printer uses one for:
  @itemlist(
    @item{@tt{cmpps}, @tt{cmppd}, @tt{cmpss}, and @tt{cmpsd}
    with a predicate below 8; and},

    @item{@tt{vcmpps}, @tt{vcmppd}, @tt{vcmpss}, and
    @tt{vcmpsd} with a predicate below 32.})

  An instruction with a @tt{lock}, @tt{notrack}, @tt{rep},
  or @tt{repne} prefix is printed without an alias even so,
  since LLVM's assembler does not recognize one there. These
  are the only aliases; otherwise, x86 text has one mnemonic
  for each instruction.

  A printer has no state, so it can print any number of
  instructions, in any order.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\x0F\xC2\xC1\x01", TextPrinter())
      decode(#"\x0F\xC2\xC1\x01", TextPrinter(~aliases: #false))
      decode(#"\x0F\x04", TextPrinter())
      TextPrinter().unknown(0, #"\x0F\x04")
  )
}

@//=============================================================================
@section(~tag: "x86-text-syntax"){Syntax}

Text follows LLVM's syntax, as @tt{llvm-objdump -d} and
@tt{llvm-mc -@""-disassemble} print it (with or without
@tt{-M intel}), so that LLVM's assembler (@tt{llvm-mc})
accepts it:
@itemlist(
  @item{@bold{AT&T syntax} has the operands in reverse
  order, a @tt{%} before a register, and a @tt{$} before an
  immediate. The mnemonic has the size suffix that LLVM
  gives it, as in @tt{movl}, @tt{callq}, or
  @tt{vcvtpd2psx}.},

  @item{@bold{Intel syntax} is LLVM's dialect, which its
  assembler accepts after @tt{.intel_syntax noprefix}. A
  memory operand has its size (such as @tt{dword ptr}), and
  a symbolic immediate is written as @tt{offset sym}.})

In both, numbers are in hexadecimal, and the target of a
relative branch is the absolute address that it refers to,
as @tt{llvm-objdump} prints it.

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

The text is @italic{not} meant to match LLVM's exactly. It
differs where LLVM's own text would not assemble to an
equivalent instruction. For instance:
@itemlist(
  @item{Where nothing in Intel syntax would show that an
  operand size is 16 bits, as for @tt{ret} with @tt{0x66},
  or a @tt{push} of a segment register, the text has a
  separate @tt{data16} prefix and the 32-bit form.},

  @item{In Intel syntax, @tt{pushf} and @tt{popf} with
  @tt{0x66} are @tt{pushfw} and @tt{popfw}.},

  @item{In Intel syntax, a 32-bit far @tt{jmp} through
  memory is @tt{jmp fword ptr}. LLVM's @tt{jmp} would
  assemble as a near jump.},

  @item{In either syntax, an EVEX zeroing without a mask is
  not shown, since it does nothing. LLVM prints it as
  @tt{{%k0} {z}}, which it cannot assemble.})

@//=============================================================================
@section(~tag: "x86-text-modes"){Natural and Exact Text}

The @rhombus(~exact) argument of a printer selects one of
two modes:
@itemlist(
  @item{In the @deftech{natural} mode (the default), the
  text is the readable form of an instruction. LLVM's
  assembler turns it into an equivalent instruction, with
  the same mnemonic and operands, but not necessarily into
  the same bytes.},

  @item{In the @deftech{exact} mode, LLVM's assembler turns
  the text into exactly the original bytes. If no text would
  do that, it is a @tt{.byte} directive with the
  instruction's bytes.})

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

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-text-natural"){Prefixes in Natural Text}

The @tech{natural} text shows only those prefixes that may
matter:
@itemlist(
  @item{@tt{lock} and @tt{notrack};},

  @item{@tt{rep} and @tt{repne}, where they are not part of
  the opcode, or are the @tt{xrelease} and @tt{xacquire}
  hints of an instruction with @tt{lock};},

  @item{an address-size prefix that the instruction does not
  use, as @tt{addr32}; and},

  @item{LLVM's @tt{{vex}} or @tt{{evex}}, where LLVM prints
  them to tell a VEX and an EVEX instruction with the same
  mnemonic and operands apart, as for AVX-VNNI.})

Prefixes that do nothing are left out, such as a segment
override on a branch, or a REX prefix with no effect. The
text also does not tell apart the forms of an instruction
that has several, from which an assembler picks the
shortest.

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-text-exact"){Additions in Exact Text}

The @tech{exact} text is the @tech{natural} text with
whatever LLVM needs to pick the original encoding. In AT&T
and Intel syntax alike, the additions are pseudo-prefixes, a
suffix, and separate prefixes.

LLVM's pseudo-prefixes are:
@itemlist(
  @item{@tt{{disp8}}, for an 8-bit displacement of zero,
  which LLVM would leave out;},

  @item{@tt{{disp32}}, for a 32-bit displacement that would
  fit in 8 bits (with EVEX, after scaling), and for a branch
  with a 32-bit offset that would fit in 8 bits;},

  @item{@tt{{vex3}}, for a three-byte VEX prefix where LLVM
  would use a two-byte one, or would swap the operands of a
  commutative instruction to make that possible;},

  @item{@tt{{evex}}, for every EVEX instruction, since LLVM
  would use VEX where it can; and},

  @item{@tt{{rex}}, for a REX prefix with no bits set
  (@tt{0x40}) that the instruction does not need.})

The suffix is @tt{.s}, as in @tt{movl.s}. It marks a
register-to-register form whose operands are encoded in the
reverse of the direction that LLVM picks by default.

Separate prefixes are statements before the instruction.
They stand for prefixes that the instruction does not imply,
or that are not in the order in which LLVM's assembler would
emit them:
@itemlist(
  @item{the names of segments (@tt{cs}, @tt{ds}, and so
  on);},

  @item{@tt{data16}, and @tt{addr32} (or @tt{addr16} in
  32-bit mode);},

  @item{@tt{lock;}, @tt{rep;}, and @tt{repne;}; and},

  @item{@tt{rex64}, and @tt{.byte} for other REX prefixes
  (as in @tt{.byte 0x44;}).})

Where it helps, an operand-size prefix is also printed
separately, with the instruction at its default operand
size. An example is the multi-byte @tt{nop}s that LLVM emits
as padding, but cannot assemble as instructions.

@//-----------------------------------------------------------------------------
@subsection(~tag: "x86-text-inexact"){Encodings without Exact Text}

An encoding is printed as @tt{.byte} in the @tech{exact}
mode when no text leads LLVM's assembler to choose it among
the encodings of the same instruction. There are many such
cases, but they are rare; none occur in the compiler output
that this library is tested against. They include the
following.

@bold{Forms that LLVM never chooses:}
@itemlist(
  @item{a form with a 16- or 32-bit immediate whose value
  would fit in a sign-extended 8-bit one (as in the last
  example above);},

  @item{a form that has a shorter alternative with the
  accumulator;},

  @item{@tt{int $3} (rather than @tt{int3}), and a shift by
  an immediate 1;},

  @item{the forms of @tt{xchg} that have a one-byte
  alternative;},

  @item{the reversed register-to-register forms that @tt{.s}
  cannot select;},

  @item{aliases of opcodes, such as @tt{0x82} in 32-bit
  mode, and the two-byte @tt{inc} and @tt{dec} of a register
  there; and},

  @item{16-bit relative branches.})

@bold{Prefixes with bits that have no effect:}
@itemlist(
  @item{a REX prefix that sets bits which the instruction
  ignores along with bits that it uses, or along with
  prefixes that the instruction implies;},

  @item{a VEX or EVEX prefix with W, R, X, B, or L set where
  they have no effect, or with other ignored bits set; and},

  @item{EVEX's @tt{L'L} with @tt{{sae}}, and an EVEX zeroing
  without a mask.})

@bold{Limits of LLVM's syntax:}
@itemlist(
  @item{several uses of 16-bit addressing, for which LLVM
  ignores @tt{{disp8}} and @tt{{disp32}}; and},

  @item{in Intel syntax, a few instructions whose operand
  size it cannot express, such as @tt{push} of a 16-bit
  immediate, and the @tt{push} and @tt{pop} of @tt{fs} and
  @tt{gs} in 64-bit mode.})

@//=============================================================================
@section(~tag: "x86-text-branches"){Reassembling Relative Branches}

In both modes, relative branches need care. The target of
one is printed as an absolute address. LLVM's assembler
cannot resolve such an address in an object file, so it
assembles the branch in its 4-byte form, with a relocation
against that address.

A client that wants text that reassembles to the original
bytes should therefore replace the targets, using
@rhombus(symbolize), with labels or with expressions
relative to a label (such as @tt{.L1+5}). See
@secref("x86-symbolization").

@//=============================================================================
@section(~tag: "x86-notation"){Notations}

A notation is what a printer prints for an instruction,
before it is rendered as text: the prefixes, the mnemonic
with its suffix, and the operands in the order of the
syntax.

@doc(
  class Notation(
    ~style: style :: Any.of(#'att, #'intel) = #'att,
    ~prefixes: prefixes :: List.of(String) = [],
    ~mnemonic: mnemonic :: String,
    ~operands: operands :: List = [],
  )
){
  The notation of an instruction:
  @itemlist(
    @item{@rhombus(style) is the syntax: AT&T or Intel.},

    @item{@rhombus(prefixes) are printed before the
    mnemonic. They are prefix mnemonics (such as
    @rhombus("lock") and @rhombus("rep")), separate prefix
    statements (such as @rhombus("data16"),
    @rhombus("rex64"), @rhombus("lock;"), or
    @rhombus(".byte 0x44;")), and LLVM's pseudo-prefixes
    (such as @rhombus("{disp32}")).
    @secref("x86-text-modes") describes them.},

    @item{@rhombus(mnemonic) is the mnemonic, such as
    @rhombus("movl"), @rhombus("mov"), or
    @rhombus(".byte").},

    @item{@rhombus(operands) are printed after the mnemonic,
    in this order.})

  Each of the @rhombus(operands) is one of the following:
  @itemlist(
    @item{an @rhombus(Operand, ~annot);},

    @item{an @rhombus(Indirect, ~class), for the operand of
    an indirect branch;},

    @item{a @rhombus(Literal, ~class), for text that has no
    operand of its own; or},

    @item{an integer, for a byte of a @tt{.byte}
    directive.})
}

@doc(
  method (notation :: Notation).to_string(
    ~separator: separator :: String = " ",
  ) :: String
){
  Returns the text of the notation: the prefixes, each
  followed by a space; the mnemonic; and, if there are any
  operands, the @rhombus(separator) and the operands,
  separated by commas.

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
  The @rhombus(operand) of an indirect branch in a notation.
  AT&T syntax marks it with a @tt{*}, as in @tt{callq *%rax}
  or @tt{jmpq *0x8(%rax)}. Intel syntax prints the operand
  as it is.
}

@doc(
  class Literal(text :: String)
){
  An operand of a notation that is printed as the
  @rhombus(text) itself, in either syntax.

  The printer uses it for the @tt{%st} (or @tt{st}, in Intel
  syntax) that LLVM shows for the implicit top of the x87
  stack. The instruction's own operand is the register
  @tt{%st(0)}.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\xDB\xE9", NotationPrinter()).operands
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
  A @tech(~key: "x86 visitor"){visitor} whose methods return
  the @rhombus(Notation, ~class) of what they visit. A
  @rhombus(TextPrinter, ~class) with the same arguments
  returns the text of that notation.

  @examples(
    ~eval: x86_eval
    ~repl:
      decode(#"\x0F\xC2\xC1\x01", NotationPrinter())
      decode(#"\x0F\xC2\xC1\x01", NotationPrinter(~aliases: #false))
      decode(#"\x0F\xC2\xC1\x01", NotationPrinter(~syntax: #'intel))
  )
}
