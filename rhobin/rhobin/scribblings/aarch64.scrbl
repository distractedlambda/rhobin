#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhombus open
      rhobin/aarch64)

@(def aarch64_eval = make_rhombus_eval())

@examples(
  ~eval: aarch64_eval
  ~hidden:
    import rhobin/aarch64
)

@title(~tag: "aarch64"){AArch64 Instructions}

@docmodule(rhobin/aarch64)

The @rhombusmodname(rhobin/aarch64) library decodes and
prints the instructions of A64, the 64-bit instruction set
of the Arm architecture, representing each as an immutable
@rhombus(aarch64.Instruction, ~class). It knows nothing
about object files or symbols; it maps 32-bit words to
instructions, and instructions to assembly text, and leaves
it to its clients (such as a disassembler of whole objects)
to decide which words to decode and what to call the
addresses they refer to.

An instruction passes through four representations on its
way to text:
@itemlist(
  @item{A @deftech{word}, the 32-bit number that encodes the
  instruction (which is stored in memory in little-endian
  byte order, regardless of the byte order of data).},

  @item{An @rhombus(aarch64.Instruction, ~class), which
  @rhombus(aarch64.decode) produces from a word: the
  @italic{architectural} instruction, as an opcode (the
  mnemonic that the Arm Architecture Reference Manual gives
  the instruction, never that of an alias) and a list of
  typed operands (registers, immediates, memory addressing
  modes, PC-relative targets as absolute addresses, and so
  on), along with the word itself and the address that it
  was decoded at.},

  @item{A @rhombus(aarch64.Notation, ~class), which
  @rhombus(aarch64.Instruction.notation) produces from an
  instruction: the mnemonic and operands to print, after
  choosing the instruction's preferred alias (such as
  @tt{mov} for an @tt{orr}, or @tt{cset} for a @tt{csinc}),
  if any.},

  @item{Text, which @rhombus(aarch64.Notation.to_string)
  produces from a notation (and
  @rhombus(aarch64.Instruction.to_string) from an
  instruction), and whose spelling follows LLVM's, so that
  LLVM's assembler accepts it.})

@examples(
  ~eval: aarch64_eval
  ~repl:
    def insn = aarch64.decode(0x910003E0)
    insn.opcode
    insn.operands
    insn.notation()
    insn.to_string()
    insn.to_string(~aliases: #false)
)

The decoder covers the whole of A64 as LLVM knows it with
every feature enabled: the base instruction set and its many
extensions (atomics, pointer authentication, memory tagging,
the memory copy and set instructions, and so on), scalar
floating point, Advanced SIMD and the cryptographic
instructions, SVE (through SVE2.2), and SME (through
SME2.2). Every word decodes to @italic{some} instruction; a
word that does not encode an instruction that this library
knows becomes an @rhombus(aarch64.Unknown, ~class), which
prints as an @tt{.inst} directive with the word itself.

@local_table_of_contents()

@//=============================================================================
@section(~tag: "aarch64-decoding"){Decoding}

@doc(
  fun aarch64.decode(
    word :: Int.in(0, 0xFFFFFFFF),
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
  ) :: aarch64.Instruction
){
  Decodes the instruction that @rhombus(word) encodes, as if
  it were at @rhombus(address), which is what the
  instruction's PC-relative operands (if any) are relative
  to. Like the processor, the decoder computes their targets
  modulo 2@superscript{64}; a branch backward from address
  @rhombus(0), for instance, targets
  @rhombus(0xFFFFFFFFFFFFFFFC).

  Decoding never fails: a @rhombus(word) that is
  unallocated, or that encodes an instruction which this
  library does not know, produces an
  @rhombus(aarch64.Unknown, ~class). Words that LLVM's
  disassembler rejects produce an
  @rhombus(aarch64.Unknown, ~class) as well, even when the
  Arm architecture assigns them a meaning (such as a memory
  copy whose registers are not distinct); in effect, the
  words that decode are exactly those that LLVM's
  disassembler accepts.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      aarch64.decode(0xD65F03C0).to_string()
      def b = aarch64.decode(0x17FFFFFF, ~address: 0x1000)
      b.operands
      b.to_string()
      aarch64.decode(0x17FFFFFF).to_string()
      aarch64.decode(0x00010000)
  )

  @margin_note{The decoder builds its tables of SVE and SME
  encodings the first time that it decodes a word from
  either part of the encoding space, which takes a few tens
  of milliseconds.}
}

@doc(
  fun aarch64.decode_bytes(
    bstr :: Bytes,
    ~start: start :: Nat = 0,
    ~end: end :: Nat = bstr.length(),
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
  ) :: List.of(aarch64.Instruction)
){
  Decodes the little-endian @tech{words} of @rhombus(bstr)
  from @rhombus(start) up to @rhombus(end), as by
  @rhombus(aarch64.decode), where the first word is at
  @rhombus(address) and each subsequent word is 4 bytes
  further on (modulo 2@superscript{64}). A partial word at
  the end of the range (i.e., when the length of the range
  is not a multiple of 4) is left out, so that a caller can
  present the remaining bytes as data.

  It is an error for @rhombus(start) to exceed
  @rhombus(end), or for @rhombus(end) to exceed the length
  of @rhombus(bstr).

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def code = #"\x1F\x20\x03\xD5\xC0\x03\x5F\xD6\x00\x00"
      def insns = aarch64.decode_bytes(code, ~address: 0x40)
      for List (insn in insns):
        [insn.address, insn.to_string()]
  )
}

@doc(
  class aarch64.Instruction(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
    word :: Int.in(0, 0xFFFFFFFF),
    opcode :: Symbol,
    operands :: List,
    quirk :: maybe(aarch64.Quirk) = #false,
  ):
    nonfinal
  property (insn :: aarch64.Instruction).size :: Int
  property (insn :: aarch64.Instruction).bytes :: ImmutableBytes
){
  A decoded instruction, which @rhombus(word) encodes, at
  @rhombus(address).

  The @rhombus(opcode) is the architectural mnemonic of the
  instruction as a symbol (such as @rhombus(#'add),
  @rhombus(#'ubfm), @rhombus(#'ldaddal), @rhombus(#'umov),
  or @rhombus(#'fmlallbb)), and never that of an alias; an
  @tt{orr} that prints as @tt{mov}, for instance, still has
  the opcode @rhombus(#'orr). The conditional branches are
  the exception, since their mnemonics include their
  conditions: their opcodes are @rhombus(#'#{b.cond}) and
  @rhombus(#'#{bc.cond}), and their first operand is the
  @rhombus(aarch64.Cond, ~class). An
  @rhombus(aarch64.Unknown, ~class) has the opcode
  @rhombus(#'unknown).

  The @rhombus(operands) are
  @rhombus(aarch64.Operand, ~class)s, in the order of the
  instruction's architectural assembly syntax (that is, as
  it prints with @rhombus(~aliases: #false)); a shift or
  extension, for instance, follows the register that it
  modifies. An opcode alone does not determine an encoding,
  since many encodings share a mnemonic; instead, the types
  of the operands distinguish them (e.g., an @tt{add} with
  an @rhombus(aarch64.Imm, ~class), with a shifted register,
  or with an extended register, or an @tt{ldr} with each of
  the addressing modes of @secref("aarch64-memory")). In
  general, an instruction's opcode and operands determine
  its encoding up to the bits that it ignores, which the
  @rhombus(quirk) accounts for.

  The @rhombus(quirk) records anything unusual about the
  encoding, as described for
  @rhombus(aarch64.Quirk, ~annot), or is @rhombus(#false)
  for an ordinary encoding.

  The @rhombus(aarch64.Instruction.size) property is always
  @rhombus(4), and the @rhombus(aarch64.Instruction.bytes)
  property is the little-endian encoding of @rhombus(word).

  An instruction can be constructed directly, but nothing
  then checks that its @rhombus(opcode), @rhombus(operands),
  and @rhombus(quirk) correspond to its @rhombus(word); in
  particular, printing it may produce text that does not
  assemble to the @rhombus(word), or that does not assemble
  at all.
}

@doc(
  class aarch64.Unknown():
    extends aarch64.Instruction
    constructor (
      address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
      word :: Int.in(0, 0xFFFFFFFF),
    )
){
  An instruction for a @rhombus(word) that does not encode
  one that this library knows, whose
  @rhombus(aarch64.Instruction.opcode) is
  @rhombus(#'unknown) and which has no operands. Its text is
  always @tt{.inst} followed by the @rhombus(word) in
  hexadecimal, which reassembles to exactly the
  @rhombus(word); as a value, it prints as a call of its
  constructor, such as @tt{Unknown(0, 65536)}.
}

@doc(
  enum aarch64.Quirk
  | noncanonical
  | unpredictable
){
  Something unusual about the encoding of an instruction:

  @itemlist(
    @item{@rhombus(#'noncanonical): the word has bits that
    the instruction ignores (such as bits that should be
    zero, or one, and are not), so that the text of the
    instruction assembles to a different word, which is the
    @italic{canonical} encoding of the same instruction.
    Examples include an exclusive load whose unused register
    field is not all ones, a logical immediate with ignored
    bits set in its rotation, an @tt{fcmp} with zero whose
    unused register field is not zero, and an Advanced SIMD
    element insertion with ignored bits set in its source
    index. Printing with @rhombus(~exact: #true) produces
    @tt{.inst} for such an instruction, whose operands are
    nonetheless as usual.},

    @item{@rhombus(#'unpredictable): the behavior of the
    instruction is @tt{CONSTRAINED UNPREDICTABLE} (such as
    an @tt{ldp} that loads the same register twice, a load
    with writeback whose base is also the transfer register,
    or a store-exclusive whose status register is also its
    source or base). LLVM's assembler refuses to assemble
    many of these instructions, and its disassembler warns
    about others. Such an instruction always prints as
    @tt{.inst}, but its operands are still decoded, for
    clients that want to inspect them.})

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def ldxr = aarch64.decode(0xC8407C20)
      ldxr.quirk
      ldxr.to_string()
      ldxr.to_string(~exact: #true)
      def ldp = aarch64.decode(0xA9400020)
      ldp.quirk
      ldp.operands
      ldp.to_string()
  )
}

@//=============================================================================
@section(~tag: "aarch64-printing"){Printing}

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

Instructions whose @rhombus(aarch64.Instruction.quirk) is
@rhombus(#'unpredictable), and
@rhombus(aarch64.Unknown, ~class)s, always print as
@tt{.inst} directives; every other instruction prints in all
four combinations of @rhombus(~aliases) and @rhombus(~exact)
as text that @tt{llvm-mc} assembles to an equivalent word.
With @rhombus(~exact: #true), the word is the original one;
with @rhombus(~exact: #false), it is the original one unless
the instruction is @rhombus(#'noncanonical), in which case
it is the canonical encoding of the same instruction. (Apart
from ignored bits, A64's text is unambiguous, so
@rhombus(~exact) changes nothing else.)

There is one caveat: a PC-relative operand (an
@rhombus(aarch64.Target, ~class)) prints as the absolute
address that it refers to, as @tt{llvm-objdump} prints it,
but @tt{llvm-mc} reads a bare number as the target of a
branch, @tt{adr}, @tt{adrp}, or literal load as an offset
from the instruction (for @tt{adrp}, from its page) instead.
Text therefore reassembles to the original word only if the
instruction was decoded at address @rhombus(0), where the
two coincide (modulo 2@superscript{64}, so that a backward
target such as @tt{0xfffffffffffffffc} is read as
@rhombus(-4)); at other addresses, a client that wants text
that reassembles should replace targets with labels or with
@tt{.}-relative expressions, using
@rhombus(aarch64.Instruction.symbolize).

@examples(
  ~eval: aarch64_eval
  ~repl:
    def bl = aarch64.decode(0x94000010, ~address: 0x1000)
    bl.to_string()
    bl.symbolize(aarch64.Symbolic(".+0x40")).to_string()
)

@doc(
  method (insn :: aarch64.Instruction).notation(
    ~aliases: aliases :: Any.to_boolean = #true,
    ~exact: exact :: Any.to_boolean = #false,
  ) :: aarch64.Notation
){
  Produces the notation to print for @rhombus(insn).

  If @rhombus(aliases) is true, the mnemonic and operands
  are those of the instruction's preferred alias, as chosen
  by the conditions of the Arm Architecture Reference Manual
  (as LLVM applies them), if it has one; otherwise, they are
  the architectural mnemonic and the
  @rhombus(aarch64.Instruction.operands) themselves. The
  aliases include @tt{mov} (for @tt{add}, @tt{orr},
  @tt{movz}, @tt{movn}, @tt{ins}, @tt{umov}, @tt{dup},
  @tt{sel}, @tt{mova}, and others), @tt{cmp}, @tt{cmn},
  @tt{tst}, @tt{neg}, @tt{mvn}, the shifts (@tt{lsl} and so
  on) and bitfield extractions and insertions (@tt{ubfx},
  @tt{bfi}, ...), the extensions (@tt{uxtb}, @tt{sxtw},
  ...), @tt{mul} and its relatives, @tt{cset} and its
  relatives, @tt{ret} (for @tt{ret x30}), the named hints
  (@tt{nop}, @tt{bti c}, @tt{paciasp}, ...), the aliases of
  @tt{sys} and @tt{sysl}, the LSE stores (@tt{stadd}, ...),
  @tt{smstart} and @tt{smstop}, and SVE's predicate moves
  and element counts; there is no @tt{bfc}, however, since
  LLVM does not print it either.

  If @rhombus(exact) is true and the
  @rhombus(aarch64.Instruction.quirk) of @rhombus(insn) is
  @rhombus(#'noncanonical), the notation is instead an
  @tt{.inst} directive with the instruction's
  @rhombus(aarch64.Instruction.word), as it always is for an
  instruction whose quirk is @rhombus(#'unpredictable) and
  for an @rhombus(aarch64.Unknown, ~class).

  An alias must assemble to the same word as the instruction
  that it stands for, so choosing one never treats an
  @rhombus(aarch64.Symbolic, ~class) operand as a known
  value; e.g., an @tt{add x0, sp, #0} prints as @tt{mov x0,
  sp} only when its @tt{#0} is an
  @rhombus(aarch64.Imm, ~class).

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def csinc = aarch64.decode(0x1A9F17E0)
      csinc.notation()
      csinc.notation(~aliases: #false)
  )
}

@doc(
  method (insn :: aarch64.Instruction).to_string(
    ~aliases: aliases :: Any.to_boolean = #true,
    ~exact: exact :: Any.to_boolean = #false,
    ~separator: separator :: String = " ",
  ) :: String
){
  Equivalent to:
  @rhombusblock(
    insn.notation(~aliases: aliases, ~exact: exact)
      .to_string(~separator: separator)
  )
}

@doc(
  class aarch64.Notation(
    mnemonic :: String,
    operands :: List.of(aarch64.Operand) = [],
  )
  method (notation :: aarch64.Notation).to_string(
    ~separator: separator :: String = " ",
  ) :: String
){
  The notation of an instruction: the @rhombus(mnemonic) to
  print (such as @rhombus("mov"), @rhombus("b.eq"), or
  @rhombus(".inst")) and the @rhombus(operands) to print
  after it. The operands are
  @rhombus(aarch64.Operand, ~class)s, even those (such as
  the @tt{c} of @tt{bti c}, or the word of an @tt{.inst}
  directive) that are merely keywords of the notation, which
  are @rhombus(aarch64.Name, ~class)s.

  The @rhombus(aarch64.Notation.to_string) method produces
  the text of the notation: the @rhombus(mnemonic), followed
  by the @rhombus(separator) and the text of the
  @rhombus(operands), separated by commas, if there are any.
  A @rhombus(separator) of @rhombus("\t") gives the layout
  of @tt{llvm-objdump}.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def notation = aarch64.decode(0xF8627820).notation()
      notation.to_string()
      notation.to_string(~separator: "\t")
  )
}

@//=============================================================================
@section(~tag: "aarch64-symbolization"){Symbolization}

A disassembler that knows an object's symbols and
relocations can present the values that refer to them
symbolically, by replacing an instruction's
@deftech{relocatable value} (the operand that a relocation
would modify, or that holds a PC-relative target) with an
@rhombus(aarch64.Symbolic, ~class) expression. An
instruction has at most one relocatable value.

@doc(
  method (insn :: aarch64.Instruction).symbolize(
    sym :: aarch64.Symbolic,
  ) :: maybe(aarch64.Instruction)
){
  Produces an instruction like @rhombus(insn), but with
  @rhombus(sym) in place of its @tech{relocatable value}, or
  @rhombus(#false) if it has none. More specifically, the
  relocatable value is one of the following:
  @itemlist(
    @item{The @rhombus(aarch64.Target, ~class) of an
    instruction that has one: a branch (including @tt{tbz},
    @tt{cbz}, and the compare-and-branch instructions, whose
    other operands are kept), an @tt{adr} or @tt{adrp}, a
    literal load or prefetch, or one of the PC-relative
    authentications (@tt{autiasppc} and the like).},

    @item{The immediate of an @tt{add}, @tt{adds}, @tt{sub},
    or @tt{subs} (immediate), whose shift (if any) is
    kept.},

    @item{The immediate of a @tt{movz}, @tt{movn}, or
    @tt{movk}, whose shift is dropped, since the relocation
    operator in @rhombus(sym) determines which part of the
    value the instruction moves.},

    @item{The offset of an @tt{ldr}, @tt{str}, or @tt{prfm}
    (or one of their byte, halfword, and sign-extending
    variants), for general-purpose and FP/SIMD registers
    alike, with an unsigned immediate offset (i.e., an
    @rhombus(aarch64.MemOffset, ~class)).})

  The result is also @rhombus(#false) if @rhombus(insn) has
  a @rhombus(aarch64.Instruction.quirk), even though it has
  a relocatable value, since such an instruction prints as
  @tt{.inst} in some or all modes, which would leave out
  @rhombus(sym). Consequently, the text of a result always
  includes @rhombus(sym), whatever the @rhombus(~aliases)
  and @rhombus(~exact) that it is printed with; when the
  result is @rhombus(#false), a client that needs the value
  to be symbolic has to express it some other way (such as
  with an @tt{.inst} directive and a @tt{.reloc} directive
  for the relocation). The result keeps the
  @rhombus(aarch64.Instruction.word) of @rhombus(insn).

  The text of @rhombus(sym) is printed as it is, so it must
  be whatever LLVM's assembler expects in that position,
  including any relocation operator (such as @tt{:lo12:} or
  @tt{:got_lo12:} for ELF, or the @tt{@"@"PAGE} and
  @tt{@"@"PAGEOFF} suffixes for Mach-O), except that the
  printer adds a @tt{#} before it where LLVM wants one: in
  an @tt{add} or @tt{sub} (or @tt{adds} or @tt{subs}) with
  a shift, where LLVM's assembler requires it (as in
  @tt{add x0, x0, #:tprel_hi12:foo, lsl #12}), and in a
  @tt{movz}, @tt{movn}, or @tt{movk}, as LLVM prints them.
  (A @tt{#} that @rhombus(sym) already starts with is left
  alone.) The @tt{#} appears only in the
  @rhombus(aarch64.Instruction.notation), not in the
  @rhombus(aarch64.Instruction.operands) of the result.

  @examples(
    ~eval: aarch64_eval
    ~defn:
      fun symbolized(word, text):
        aarch64.decode(word).symbolize(aarch64.Symbolic(text))
    ~repl:
      symbolized(0x90000000, "foo").to_string()
      symbolized(0x91000000, ":lo12:foo").to_string()
      symbolized(0xF9400001, ":got_lo12:foo").to_string()
      symbolized(0x91400000, ":tprel_hi12:foo").to_string()
      symbolized(0xD2A00000, ":abs_g1:foo").to_string()
      symbolized(0x94000000, "_foo").to_string()
      symbolized(0xD65F03C0, "foo")
  )
}

@doc(
  class aarch64.Symbolic(text :: String):
    implements aarch64.Operand
){
  An expression in place of a number (an immediate, a
  target, or an offset), which prints as the @rhombus(text)
  itself, such as @rhombus("foo"), @rhombus(":lo12:foo"), or
  @rhombus(".+8"). In the notation of an instruction, it can
  get a @tt{#} in front, as described for
  @rhombus(aarch64.Instruction.symbolize).

  The printer treats a symbolic value as unknown; that is,
  no alias is chosen whose conditions depend on a value that
  a @rhombus(aarch64.Symbolic, ~class) stands for.
}

@//=============================================================================
@section(~tag: "aarch64-operands"){Operands}

The operands of instructions (and of their notation) are
represented by the classes of this section and the ones that
follow it, each of which implements
@rhombus(aarch64.Operand, ~class). Every operand is
immutable and compares structurally with @rhombus(==), and
the @rhombus(aarch64.Operand.to_string) method of each
produces its text, as LLVM spells it.

An operand records only what its text conveys, and not how
an instruction encodes it; the same
@rhombus(aarch64.Reg, ~class), for instance, can come from
any of an instruction's register fields. An
@rhombus(aarch64.Imm, ~class) records a little more than its
value, however, so as to print it as LLVM does (namely,
@rhombus(aarch64.Imm.decimal)), but that hint takes no part
in @rhombus(==).

@doc(
  interface aarch64.Operand
  method (op :: aarch64.Operand).to_string() :: String
){
  An operand of an instruction, or of its notation, whose
  @rhombus(aarch64.Operand.to_string) method produces its
  assembly text.
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "aarch64-general"){General Operands}

@doc(
  class aarch64.Reg(kind :: aarch64.RegKind, number :: Int.in(0, 31)):
    implements aarch64.Operand
  property (reg :: aarch64.Reg).is_x :: Boolean
  property (reg :: aarch64.Reg).is_gpr :: Boolean
  property (reg :: aarch64.Reg).is_zr :: Boolean
  property (reg :: aarch64.Reg).is_sp :: Boolean
  enum aarch64.RegKind
  | x
  | w
  | sp
  | wsp
  | b
  | h
  | s
  | d
  | q
){
  A register, which is either a general-purpose register
  (whose @rhombus(kind) is @rhombus(#'x) or @rhombus(#'w)
  for its 64-bit or 32-bit view, or @rhombus(#'sp) or
  @rhombus(#'wsp) for the stack pointer's) or a scalar view
  of an FP/SIMD register (whose @rhombus(kind) is
  @rhombus(#'b), @rhombus(#'h), @rhombus(#'s),
  @rhombus(#'d), or @rhombus(#'q), by its width). A
  general-purpose register numbered @rhombus(31) is the zero
  register (@tt{xzr} or @tt{wzr}) when its @rhombus(kind) is
  @rhombus(#'x) or @rhombus(#'w), and the stack pointer
  otherwise; it is an error to construct a stack pointer
  with any other @rhombus(number).

  The @rhombus(aarch64.Reg.is_x) property reports whether
  @rhombus(reg) is a 64-bit general-purpose register
  (including @tt{sp}), @rhombus(aarch64.Reg.is_gpr) whether
  it is a general-purpose register at all,
  @rhombus(aarch64.Reg.is_zr) whether it is a zero register,
  and @rhombus(aarch64.Reg.is_sp) whether it is a stack
  pointer.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      aarch64.Reg(#'x, 31).to_string()
      aarch64.Reg(#'sp, 31).to_string()
      aarch64.Reg(#'q, 7).to_string()
  )
}

@doc(
  class aarch64.Imm(value :: Int, decimal :: Boolean = #false):
    implements aarch64.Operand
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
      aarch64.Imm(4, #true).to_string()
      aarch64.Imm(4) == aarch64.Imm(4, #true)
  )
}

@doc(
  class aarch64.FImm(value :: Flonum):
    implements aarch64.Operand
){
  A floating-point immediate, as of @tt{fmov} (or the zero
  of @tt{fcmp}), which prints with eight decimal places
  (such as @tt{#1.50000000}), as LLVM prints it, except for
  zero, which prints as @tt{#0.0}. Eight places suffice for
  every value that an instruction can encode.
}

@doc(
  class aarch64.Shift(kind :: aarch64.ShiftKind, amount :: Nat):
    implements aarch64.Operand
  enum aarch64.ShiftKind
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
  class aarch64.Extend(
    kind :: aarch64.ExtendKind,
    amount :: maybe(Nat) = #false,
  ):
    implements aarch64.Operand
  enum aarch64.ExtendKind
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
  class aarch64.Cond(code :: Int.in(0, 15)):
    implements aarch64.Operand
  property (c :: aarch64.Cond).name :: String
  property (c :: aarch64.Cond).inverse :: aarch64.Cond
){
  A condition code, as of a conditional branch or select,
  which prints as its name: @tt{eq}, @tt{ne}, @tt{hs},
  @tt{lo}, @tt{mi}, @tt{pl}, @tt{vs}, @tt{vc}, @tt{hi},
  @tt{ls}, @tt{ge}, @tt{lt}, @tt{gt}, @tt{le}, @tt{al}, or
  @tt{nv} (by @rhombus(code), and as LLVM names them, with
  @tt{hs} and @tt{lo} rather than @tt{cs} and @tt{cc}).

  The @rhombus(aarch64.Cond.name) property is the
  condition's name, and the @rhombus(aarch64.Cond.inverse)
  property is the condition that holds exactly when
  @rhombus(c) does not, except that the inverse of @tt{al}
  is @tt{nv} and vice versa (both of which always hold).
}

@doc(
  class aarch64.Target(
    address :: Int.in(0, 0xFFFFFFFFFFFFFFFF),
  ):
    implements aarch64.Operand
){
  The absolute @rhombus(address) that a PC-relative operand
  refers to (i.e., the address of the instruction plus its
  offset, modulo 2@superscript{64}, as the processor
  computes it), or for @tt{adrp}, the address of the 4 KiB
  page that it refers to. It prints as the address in
  hexadecimal, without a @tt{#}, as @tt{llvm-objdump} prints
  it; see @secref("aarch64-printing") for why such text
  reassembles only for an instruction at address
  @rhombus(0).

  A client that wants the offset from the instruction
  instead can compute it modulo 2@superscript{64}, as a
  signed number, so that a target beyond either end of the
  address space is not mistaken for one near the other end.
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "aarch64-memory"){Memory Operands}

The base of an address is a 64-bit general-purpose register
(an @rhombus(aarch64.Reg, ~class) whose
@rhombus(aarch64.Reg.kind) is @rhombus(#'x) or
@rhombus(#'sp)) or, for SVE's vector addressing modes, an
@rhombus(aarch64.ZReg, ~class).

@doc(
  class aarch64.MemOffset(
    base :: aarch64.Reg || aarch64.ZReg,
    offset :: Int || aarch64.Symbolic = 0,
  ):
    implements aarch64.Operand
){
  An address at an immediate @rhombus(offset) (in bytes)
  from @rhombus(base), without writeback, which prints as
  @tt{[x0]} for a zero @rhombus(offset), as @tt{[x0, #0x8]}
  for another number, and as @tt{[x0, :lo12:foo]} for an
  @rhombus(aarch64.Symbolic, ~class) (from
  @rhombus(aarch64.Instruction.symbolize)).
}

@doc(
  class aarch64.MemPreIndex(base :: aarch64.Reg, offset :: Int):
    implements aarch64.Operand
  class aarch64.MemPostIndex(
    base :: aarch64.Reg,
    offset :: Int || aarch64.Reg,
  ):
    implements aarch64.Operand
){
  An address with writeback: @rhombus(base) plus
  @rhombus(offset), which is the address accessed and then
  the new value of the @rhombus(base) (the pre-indexed form,
  @tt{[sp, #-0x10]!}), or @rhombus(base) itself, after which
  the @rhombus(offset) is added to the @rhombus(base) (the
  post-indexed form, @tt{[x0], #0x10}). A post-indexed
  @rhombus(offset) can be a register (@tt{[x0], x2}), as in
  the structure loads and stores of Advanced SIMD.
}

@doc(
  class aarch64.MemIndex(
    base :: aarch64.Reg || aarch64.ZReg,
    index :: aarch64.Reg || aarch64.ZReg,
    modifier :: maybe(aarch64.Shift || aarch64.Extend) = #false,
  ):
    implements aarch64.Operand
){
  An address at a register offset: @rhombus(base) plus
  @rhombus(index), after the @rhombus(modifier) (if any)
  shifts or extends it, such as @tt{[x1, x2]}, @tt{[x1, x2,
  lsl #3]}, or @tt{[x1, w2, sxtw]}. In SVE's vector
  addressing modes, the @rhombus(base) or @rhombus(index)
  (or both) can be a vector, such as @tt{[x0, z1.d, lsl #3]}
  or @tt{[z0.d, z1.d, lsl #2]}.
}

@doc(
  class aarch64.MemVL(base :: aarch64.Reg, offset :: Int):
    implements aarch64.Operand
){
  An address at an @rhombus(offset) in multiples of the
  vector length (or of the predicate length, for a
  predicate) from @rhombus(base), as of SVE's and SME's
  loads and stores, which prints as @tt{[x0, #1, mul vl]},
  or as @tt{[x0]} for a zero @rhombus(offset).
}

@doc(
  class aarch64.Writeback(
    operand :: aarch64.Reg || aarch64.MemOffset,
  ):
    implements aarch64.Operand
){
  An @rhombus(operand) that an instruction updates, as do
  the memory copy and set instructions (@tt{cpyfp},
  @tt{setp}, ...), which prints with a trailing @tt{!}, such
  as @tt{[x0]!} or @tt{x2!}.
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "aarch64-system"){System Operands}

@doc(
  class aarch64.SysReg(
    op0 :: Int.in(0, 3),
    op1 :: Int.in(0, 7),
    crn :: Int.in(0, 15),
    crm :: Int.in(0, 15),
    op2 :: Int.in(0, 7),
    ~write: write :: Boolean = #false,
  ):
    implements aarch64.Operand
  property (reg :: aarch64.SysReg).encoding :: Int
  property (reg :: aarch64.SysReg).name :: maybe(String)
){
  A system register of @tt{mrs} or @tt{msr} (or of @tt{mrrs}
  or @tt{msrr}), as identified by its encoding, where
  @rhombus(write) indicates whether it is written (by
  @tt{msr} or @tt{msrr}) rather than read. It prints by name
  (such as @tt{tpidr_el0}) if it has one for that direction
  of access, and otherwise in the generic form that spells
  out its fields, such as @tt{s3_0_c15_c2_0} (for an
  @rhombus(op0) of @rhombus(3), an @rhombus(op1) of
  @rhombus(0), a @rhombus(crn) of @rhombus(15), a
  @rhombus(crm) of @rhombus(2), and an @rhombus(op2) of
  @rhombus(0)).

  The @rhombus(aarch64.SysReg.encoding) property packs the
  fields into the 16-bit number @tt{op0:op1:CRn:CRm:op2}
  (from @rhombus(op0) in the two most significant bits to
  @rhombus(op2) in the three least), which is how the Arm
  Architecture Reference Manual numbers system registers,
  and which bits 20 through 5 of @tt{mrs} and @tt{msr} hold;
  the @rhombus(aarch64.SysReg.name) property is the
  register's name for the direction of access, or
  @rhombus(#false) if it has none.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def mrs = aarch64.decode(0xD53BD040)
      mrs.to_string()
      def reg :: aarch64.SysReg = mrs.operands[1]
      reg.encoding
      reg.name
  )

  The names come from a table of common registers, which is
  far from complete; any register without a name, however,
  prints in the generic form, which LLVM accepts for every
  register. A register that only allows reads has no name
  when @rhombus(write) is true, and vice versa, since LLVM
  refuses such names. An @rhombus(op0) of @rhombus(0) or
  @rhombus(1) does not identify a system register, but LLVM
  decodes otherwise-unallocated instructions with such
  encodings as @tt{mrs} and @tt{msr}, and so does this
  library (with no name).
}

@doc(
  class aarch64.PState(field :: Symbol):
    implements aarch64.Operand
){
  A field of @tt{PSTATE} that @tt{msr} (immediate) writes,
  such as @rhombus(#'daifset), @rhombus(#'spsel), or
  @rhombus(#'svcrsm), which prints as its name.
}

@doc(
  class aarch64.CReg(number :: Int.in(0, 15)):
    implements aarch64.Operand
){
  One of the @tt{CRn} and @tt{CRm} operands of @tt{sys} and
  @tt{sysl} (and their relatives), such as @tt{c7}.
}

@doc(
  class aarch64.Barrier(
    option :: Int.in(0, 15),
    ~nxs: nxs :: Boolean = #false,
  ):
    implements aarch64.Operand
){
  The option of a barrier (@tt{dmb}, @tt{dsb}, or @tt{isb}),
  which prints by name (such as @tt{ish}) if it has one, and
  otherwise as an immediate (such as @tt{#0x4}). The only
  option of @tt{isb} is @tt{sy}; its reserved ones decode as
  @rhombus(aarch64.Imm, ~class)s, since the names of the
  other barriers' options do not apply to it.

  If @rhombus(nxs) is true, it is instead the option of the
  nXS form of @tt{dsb} (such as @tt{ishnxs}), and
  @rhombus(option) must be one of @rhombus(3), @rhombus(7),
  @rhombus(11), and @rhombus(15).
}

@doc(
  class aarch64.Prefetch(op :: Int.in(0, 31)):
    implements aarch64.Operand
){
  The operation of a prefetch (@tt{prfm} or @tt{prfum}),
  which prints by name (such as @tt{pldl1keep}) if it has
  one, and otherwise as an immediate (such as @tt{#0x1f}).
  SVE's prefetches use @rhombus(aarch64.SVEPrefetch, ~class)
  instead.
}

@doc(
  class aarch64.Name(text :: String):
    implements aarch64.Operand
){
  A keyword of the notation that has no meaning as an
  operand of the instruction itself, which prints as its
  @rhombus(text); examples include the operations of the
  aliases of @tt{sys} (the @tt{civac} of @tt{dc civac, x1}),
  the target of @tt{bti}, the @tt{csync} of @tt{psb csync},
  and the word of an @tt{.inst} directive.
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "aarch64-simd"){Advanced SIMD Operands}

A vector register is described by its number, the
@rhombus(aarch64.ElemSize, ~annot) of its elements, and (for
a whole register) the number of elements, which together
make up its @deftech{arrangement} (such as @tt{16b} or
@tt{2d}). The scalar views of the same registers (@tt{b0},
@tt{q1}, ...) are @rhombus(aarch64.Reg, ~class)s.

@doc(
  enum aarch64.ElemSize
  | b
  | h
  | s
  | d
  | q
){
  The size of a vector element: 8, 16, 32, 64, or 128 bits,
  respectively. The sizes are shared with SVE and SME.
}

@doc(
  class aarch64.VReg(
    number :: Int.in(0, 31),
    size :: aarch64.ElemSize,
    lanes :: PosInt,
  ):
    implements aarch64.Operand
){
  A vector register with an @tech{arrangement} of
  @rhombus(lanes) elements of the given @rhombus(size), such
  as @tt{v0.16b}.
}

@doc(
  class aarch64.VElem(
    number :: Int.in(0, 31),
    size :: aarch64.ElemSize,
    index :: Nat,
    lanes :: maybe(PosInt) = #false,
  ):
    implements aarch64.Operand
){
  An element of a vector register, such as @tt{v1.d[1]}, or
  when @rhombus(lanes) is not @rhombus(#false), the
  @rhombus(index)th group of @rhombus(lanes) elements, as of
  the dot-product instructions (such as the @tt{v2.4b[1]} of
  @tt{sdot v0.4s, v1.16b, v2.4b[1]}).
}

@doc(
  class aarch64.VSegment(number :: Int.in(0, 31), index :: Nat):
    implements aarch64.Operand
){
  A segment of a vector register that holds the indices of a
  table lookup (@tt{luti2} or @tt{luti4}), such as
  @tt{v2[1]}.
}

@doc(
  class aarch64.VList(
    first :: Int.in(0, 31),
    count :: Int.in(1, 4),
    size :: aarch64.ElemSize,
    lanes :: PosInt,
  ):
    implements aarch64.Operand
  class aarch64.VListElem(
    first :: Int.in(0, 31),
    count :: Int.in(1, 4),
    size :: aarch64.ElemSize,
    index :: Nat,
  ):
    implements aarch64.Operand
){
  A list of @rhombus(count) consecutive vector registers,
  starting with @rhombus(first) and wrapping around from
  @tt{v31} to @tt{v0}, as of the structure loads and stores
  and the table lookups; the registers all have the
  @tech{arrangement} given by @rhombus(lanes) and
  @rhombus(size) (the first form, such as @tt{{v0.16b,
  v1.16b}}), or they all have their @rhombus(index)th
  element of the given @rhombus(size) selected (the second
  form, such as @tt{{v0.s, v1.s}[1]}).
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "aarch64-sve"){SVE Operands}

In SVE, the element size of a register is optional, since
some instructions (such as unpredicated loads and stores,
and the bitwise operations) treat registers as a whole;
where an operand takes a
@rhombus(maybe(aarch64.ElemSize), ~annot), @rhombus(#false)
means that no size is printed.

@doc(
  class aarch64.ZReg(
    number :: Int.in(0, 31),
    size :: maybe(aarch64.ElemSize) = #false,
  ):
    implements aarch64.Operand
  class aarch64.ZElem(
    number :: Int.in(0, 31),
    size :: maybe(aarch64.ElemSize),
    index :: Nat,
  ):
    implements aarch64.Operand
){
  A scalable vector register, such as @tt{z0.s} or @tt{z0}
  (the first form), and an element (or a 128-bit segment) of
  one, such as @tt{z1.s[2]} or @tt{z0[1]} (the second form).
}

@doc(
  class aarch64.PReg(
    number :: Int.in(0, 15),
    size :: maybe(aarch64.ElemSize) = #false,
    qualifier :: maybe(aarch64.PredQualifier) = #false,
  ):
    implements aarch64.Operand
  class aarch64.PNReg(
    number :: Int.in(0, 15),
    size :: maybe(aarch64.ElemSize) = #false,
    qualifier :: maybe(aarch64.PredQualifier) = #false,
  ):
    implements aarch64.Operand
  enum aarch64.PredQualifier
  | z
  | m
){
  A predicate register (the first form), such as @tt{p0.b}
  or @tt{p2}, and a predicate-as-counter register (the
  second form), such as @tt{pn8.b}. As a governing
  predicate, either can have a @rhombus(qualifier), which
  says whether the instruction sets its inactive elements to
  zero (@rhombus(#'z), as in @tt{p1/z}) or leaves them
  unchanged (@rhombus(#'m), as in @tt{p2/m}).
}

@doc(
  class aarch64.ZList(
    first :: Int.in(0, 31),
    count :: Int.in(1, 4),
    size :: maybe(aarch64.ElemSize),
    stride :: PosInt = 1,
  ):
    implements aarch64.Operand
  class aarch64.PList(
    first :: Int.in(0, 15),
    count :: Int.in(1, 4),
    size :: maybe(aarch64.ElemSize),
  ):
    implements aarch64.Operand
){
  A list of @rhombus(count) scalable vector registers (the
  first form), starting with @rhombus(first) and each
  @rhombus(stride) registers after the previous one (modulo
  32), such as @tt{{z0.s, z1.s}} or (with a @rhombus(stride)
  of @rhombus(8), as in SME2's strided lists) @tt{{z0.s,
  z8.s}}; and a list of @rhombus(count) consecutive
  predicate registers (the second form), such as @tt{{p0.b,
  p1.b}}.
}

@doc(
  class aarch64.PElem(
    reg :: aarch64.PReg || aarch64.PNReg,
    index :: aarch64.Reg,
    offset :: Nat,
  ):
    implements aarch64.Operand
){
  An element of a predicate register that a general-purpose
  register and an immediate @rhombus(offset) select, as of
  @tt{psel}, such as @tt{p2.s[w12, 1]}.
}

@doc(
  class aarch64.Indexed(
    base :: aarch64.Operand,
    index :: Nat,
    ~mul_vl: mul_vl :: Boolean = #false,
  ):
    implements aarch64.Operand
){
  An operand with an immediate @rhombus(index), such as
  @tt{pn8[1]} (of @tt{pext}), @tt{zt0[8]}, or @tt{{z15,
  z16}[0]}, or if @rhombus(mul_vl) is true, with an index in
  multiples of the vector length, such as @tt{zt0[2, mul
  vl]}.
}

@doc(
  class aarch64.Pattern(code :: Int.in(0, 31)):
    implements aarch64.Operand
  class aarch64.Mul(factor :: PosInt):
    implements aarch64.Operand
){
  A predicate constraint (the first form), as of @tt{ptrue}
  and the element counts (@tt{cntd} and so on), which prints
  by name (such as @tt{vl8}, @tt{mul3}, or @tt{all}) if it
  has one, and otherwise as an immediate (such as @tt{#14});
  and the multiplier of an element count (the second form),
  such as @tt{mul #4}.
}

@doc(
  class aarch64.SVEPrefetch(op :: Int.in(0, 15)):
    implements aarch64.Operand
){
  The operation of an SVE prefetch (@tt{prfb} and so on),
  which prints by name (such as @tt{pldl1keep}) if it has
  one, and otherwise as an immediate (such as @tt{#6}).
}

@//-----------------------------------------------------------------------------
@subsection(~tag: "aarch64-sme"){SME Operands}

@doc(
  class aarch64.ZA(
    tile :: maybe(Nat) = #false,
    size :: maybe(aarch64.ElemSize) = #false,
    direction :: maybe(aarch64.TileDirection) = #false,
  ):
    implements aarch64.Operand
  enum aarch64.TileDirection
  | h
  | v
){
  SME's ZA array as a whole (@tt{za}, or with an element
  @rhombus(size), @tt{za.s}), one of its tiles (@tt{za1.s}),
  or the horizontal or vertical slices of a tile
  (@tt{za1h.s}), as selected by a @rhombus(direction), from
  which a @rhombus(aarch64.ZASlice, ~class) selects one or
  more by index.

  It is an error for a @rhombus(direction) to be given
  without a @rhombus(tile), for a @rhombus(tile) to be given
  without a @rhombus(size), or for the @rhombus(tile) to be
  out of range for the @rhombus(size) (whose tiles are
  numbered from @rhombus(0) up to @rhombus(0) for
  @rhombus(#'b), @rhombus(1) for @rhombus(#'h), @rhombus(3)
  for @rhombus(#'s), @rhombus(7) for @rhombus(#'d), and
  @rhombus(15) for @rhombus(#'q)), since none of these
  combinations can be written in assembly.
}

@doc(
  class aarch64.ZASlice(
    array :: aarch64.ZA,
    index :: aarch64.Reg,
    offset :: Nat,
    ~count: count :: PosInt = 1,
    ~vg: vg :: maybe(PosInt) = #false,
  ):
    implements aarch64.Operand
){
  The slices of ZA (or of a tile of it) that a
  general-purpose register @rhombus(index) and an immediate
  @rhombus(offset) select, or that @rhombus(count)
  consecutive offsets from @rhombus(offset) select, in
  vector groups of @rhombus(vg) (if it is not
  @rhombus(#false)), such as @tt{za0h.s[w12, 3]},
  @tt{za.d[w8, 0, vgx2]}, or @tt{za.s[w8, 0:3, vgx4]}.
}

@doc(
  class aarch64.TileList(mask :: Int.in(0, 255)):
    implements aarch64.Operand
){
  The 64-bit tiles of ZA that @rhombus(mask) selects (one
  per bit, from @tt{za0.d} in the least significant bit to
  @tt{za7.d} in the most), as of @tt{zero}. It prints as a
  list of tiles of one size, the largest that makes up the
  selection exactly, as LLVM prints it: @tt{{za}} for all of
  them, and otherwise a list such as @tt{{za0.h}},
  @tt{{za0.s, za2.s}}, or @tt{{za0.d, za3.d}}.
}

@doc(
  class aarch64.ZTReg(number :: Int.in(0, 0) = 0):
    implements aarch64.Operand
){
  SME2's lookup-table register, @tt{zt0}.
}

@doc(
  class aarch64.Braced(operand :: aarch64.Operand):
    implements aarch64.Operand
){
  An @rhombus(operand) in braces, as a list of one element,
  such as @tt{{za0h.b[w12, 0]}} or @tt{{zt0}}.
}
