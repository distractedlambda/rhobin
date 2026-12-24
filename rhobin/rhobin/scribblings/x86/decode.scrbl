#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/x86/decode open
      rhobin/x86/operand open
      rhobin/x86/text open
      rhobin/x86/visitor open
      rhombus open)

@(def x86_eval = make_rhombus_eval())

@examples(
  ~eval: x86_eval
  ~hidden:
    import rhobin/x86 open
)

@title(~tag: "x86-decoding"){Decoding}

@docmodule(~open, rhobin/x86/decode)

Decoding never fails on a nonempty range of bytes: bytes
that do not begin an instruction that this library knows are
visited by @rhombus(InstructionVisitor.unknown), which
receives just the first byte (so that decoding can resume at
the next), except that for an instruction cut short by the
end of the range, it receives the rest of the range. An
instruction longer than 15 bytes (which can only happen with
redundant prefixes) is likewise invalid, and its first byte
is unknown, as on the processor.

Where LLVM's disassembler and the processor disagree about
an encoding that no compiler emits, the decoder mostly
follows LLVM, so that the encodings that it decodes are
essentially those that LLVM's disassembler accepts. The
choices that matter, including the few places where the
decoder deliberately differs from LLVM, are as follows:
@itemlist(
  @item{Of several segment-override prefixes, the last
  applies, as does the last of @tt{0xF2} and @tt{0xF3}; a
  REX prefix applies only immediately before the opcode (a
  legacy prefix after it voids it). Where @tt{0xF2},
  @tt{0xF3}, or @tt{0x66} selects no form of an instruction,
  or a form that is invalid with the instruction's ModRM
  byte, the form without the prefix is selected, and
  @tt{0x66} is then an operand-size prefix. Like LLVM,
  relative jumps and near returns in 64-bit mode take
  @tt{0x66} as an operand-size prefix (as on AMD's
  processors, but not Intel's), but near calls and indirect
  jumps ignore it (as on Intel's, but not AMD's).},

  @item{Like LLVM, the decoder accepts @tt{0x66}, @tt{0xF2},
  @tt{0xF3}, and REX prefixes before a VEX or EVEX prefix,
  ignoring @tt{0x66} and REX (and showing @tt{rep} or
  @tt{repne}), and it rejects a @tt{lock} prefix there (as
  an unknown byte), and a VEX or EVEX prefix whose @tt{vvvv}
  (or @tt{V'}) field names a register that the instruction
  does not use. An EVEX @tt{L'L} of 3 is taken as 512 bits.
  Outside 64-bit mode, @tt{0xC4}, @tt{0xC5}, and @tt{0x62}
  begin VEX and EVEX prefixes only if the next byte is at
  least @tt{0xC0} (which @tt{les}, @tt{lds}, and @tt{bound}
  cannot have), and the top bit of @tt{vvvv} is ignored, but
  still must be clear if the instruction does not use
  @tt{vvvv}.},

  @item{Unlike LLVM, the decoder takes the register of an
  @tt{is4} immediate (as of FMA4 and @tt{vblendvps}) from
  only three bits outside 64-bit mode, where LLVM shows the
  nonexistent @tt{xmm8} through @tt{xmm15}; it rejects a VEX
  or EVEX form whose W bit selects a 64-bit general-purpose
  register outside 64-bit mode (except where LLVM ignores W
  in a VEX form, or in a @tt{vmovd}); and it decodes
  CMPccXADD, the @tt{fsgsbase} instructions,
  @tt{prefetchit0} and @tt{prefetchit1}, MOVRS, and
  @tt{urdmsr} and @tt{uwrmsr} only in 64-bit mode.},

  @item{A SIB byte without an index produces a
  @rhombus(Memory, ~class) whose index is @tt{%riz} (or
  @tt{%eiz}) where the other fields would not otherwise
  imply the SIB byte, as LLVM shows it, and the @tt{%ds}
  segment of a string instruction's source is left out, as
  LLVM's assembler leaves it out.},

  @item{A 16-bit absolute address (outside 64-bit mode, with
  @tt{0x67}) is zero-extended, as on the processor, and does
  not show the prefix, whereas LLVM sign-extends the address
  and shows an @tt{addr16} that its assembler takes for part
  of a different instruction.})

@doc(
  fun decode(
    bstr :: Bytes,
    visitor :: InstructionVisitor,
    ~start: start :: Nat = 0,
    ~end: end :: Nat = bstr.length(),
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~mode: mode :: Any.of(64, 32) = 64,
  )
){
  Decodes the instruction that starts at @rhombus(start) in
  @rhombus(bstr), reading no further than @rhombus(end), in
  64-bit or 32-bit @rhombus(mode), as if it were at
  @rhombus(address), and visits it with the
  @rhombus(visitor), by either
  @rhombus(InstructionVisitor.instruction) or (if the bytes
  do not begin an instruction that this library knows, as
  described above) @rhombus(InstructionVisitor.unknown). The
  result is whatever that method returns. The next
  instruction is at @rhombus(start) plus the length of the
  bytes that the method receives.

  The @rhombus(address) is what the instruction's relative
  branch target (if any) is relative to. The decoder
  computes targets modulo 2@superscript{64} in 64-bit mode,
  and modulo 2@superscript{32} in 32-bit mode; the target of
  @tt{EB FC} (a two-byte @tt{jmp} back by 4 bytes) at
  address @rhombus(0), for instance, is
  @rhombus(0xFFFFFFFFFFFFFFFE) in 64-bit mode and
  @rhombus(0xFFFFFFFE) in 32-bit mode.

  It is an error for the range from @rhombus(start) to
  @rhombus(end) to be empty, for @rhombus(end) to exceed the
  length of @rhombus(bstr), or for @rhombus(address) to
  exceed 2@superscript{32} - 1 in 32-bit mode.

  @examples(
    ~eval: x86_eval
    ~defn:
      class Lengths():
        extends InstructionVisitor
        override method instruction(address, bytes, mnemonic, operands, encoding):
          [mnemonic, bytes.length()]
        override method unknown(address, bytes):
          [#'unknown, bytes.length()]
    ~repl:
      decode(#"\xC3", TextPrinter())
      decode(#"\xEB\xFE", TextPrinter(), ~address: 0x1000)
      decode(#"\x40", TextPrinter(), ~mode: 32)
      decode(#"\x40", Lengths())
      decode(#"\xE8\x00\x00", Lengths())
      decode(#"\x0F\x04\x90", Lengths())
      decode(Bytes.make(15, 0x66) ++ #"\x90", Lengths())
  )
}

@doc(
  fun decode_all(
    bstr :: Bytes,
    visitor :: InstructionVisitor,
    ~start: start :: Nat = 0,
    ~end: end :: Nat = bstr.length(),
    ~address: address :: Int.in(0, 0xFFFFFFFFFFFFFFFF) = 0,
    ~mode: mode :: Any.of(64, 32) = 64,
  ) :: List
){
  Decodes the instructions of @rhombus(bstr) from
  @rhombus(start) up to @rhombus(end), one after another, as
  by @rhombus(decode), and returns a list of what the
  @rhombus(visitor)'s methods return for them. The first
  instruction is at @rhombus(address), and each subsequent
  one follows the one before it (with addresses that wrap
  around to @rhombus(0) after 2@superscript{64} - 1, or
  after 2@superscript{32} - 1 in 32-bit mode). The visited
  bytes cover the range exactly, since those that do not
  decode are visited, too; for an empty range, the result is
  an empty list.

  It is an error for @rhombus(start) to exceed
  @rhombus(end), for @rhombus(end) to exceed the length of
  @rhombus(bstr), or for @rhombus(address) to exceed
  2@superscript{32} - 1 in 32-bit mode.

  @examples(
    ~eval: x86_eval
    ~defn:
      class Lines():
        extends InstructionVisitor
        field printer: TextPrinter()
        override method instruction(address, bytes, mnemonic, operands, encoding):
          [address, printer.instruction(address, bytes, mnemonic, operands, encoding)]
        override method unknown(address, bytes):
          [address, printer.unknown(address, bytes)]
    ~repl:
      def code = #"\x55\x48\x89\xE5\x5D\xC3\x0F"
      decode_all(code, TextPrinter())
      decode_all(code, Lines(), ~address: 0x400)
  )
}
