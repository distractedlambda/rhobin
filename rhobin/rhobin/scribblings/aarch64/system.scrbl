#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/aarch64/operand open
      rhobin/aarch64/scalable open
      rhobin/aarch64/system open
      rhombus open:
        except: Name)

@(def aarch64_eval = make_rhombus_eval())

@examples(
  ~eval: aarch64_eval
  ~hidden:
    import rhobin/aarch64 open
)

@title(~tag: "aarch64-system"){System Operands}

@docmodule(~open, rhobin/aarch64/system)

@doc(
  class SysReg(
    op0 :: Int.in(0, 3),
    op1 :: Int.in(0, 7),
    crn :: Int.in(0, 15),
    crm :: Int.in(0, 15),
    op2 :: Int.in(0, 7),
    ~write: write :: Boolean = #false,
  ):
    implements Operand
  property (reg :: SysReg).encoding :: Int
  property (reg :: SysReg).name :: maybe(String)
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

  The @rhombus(SysReg.encoding) property packs the fields
  into the 16-bit number @tt{op0:op1:CRn:CRm:op2} (from
  @rhombus(op0) in the two most significant bits to
  @rhombus(op2) in the three least), which is how the Arm
  Architecture Reference Manual numbers system registers,
  and which bits 20 through 5 of @tt{mrs} and @tt{msr} hold;
  the @rhombus(SysReg.name) property is the register's name
  for the direction of access, or @rhombus(#false) if it has
  none.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      def reg = SysReg(3, 3, 13, 0, 2)
      reg.to_string()
      reg.encoding
      reg.name
      SysReg(3, 0, 15, 2, 0).to_string()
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
  class PState(field :: Symbol):
    implements Operand
){
  A field of @tt{PSTATE} that @tt{msr} (immediate) writes,
  such as @rhombus(#'daifset), @rhombus(#'spsel), or
  @rhombus(#'svcrsm), which prints as its name.
}

@doc(
  class CReg(number :: Int.in(0, 15)):
    implements Operand
){
  One of the @tt{CRn} and @tt{CRm} operands of @tt{sys} and
  @tt{sysl} (and their relatives), such as @tt{c7}.
}

@doc(
  class Barrier(
    option :: Int.in(0, 15),
    ~nxs: nxs :: Boolean = #false,
  ):
    implements Operand
){
  The option of a barrier (@tt{dmb}, @tt{dsb}, or @tt{isb}),
  which prints by name (such as @tt{ish}) if it has one, and
  otherwise as an immediate (such as @tt{#0x4}). The only
  option of @tt{isb} is @tt{sy}; its reserved ones decode as
  @rhombus(Imm, ~class)s, since the names of the other
  barriers' options do not apply to it.

  If @rhombus(nxs) is true, it is instead the option of the
  nXS form of @tt{dsb} (such as @tt{ishnxs}), and
  @rhombus(option) must be one of @rhombus(3), @rhombus(7),
  @rhombus(11), and @rhombus(15).
}

@doc(
  class Prefetch(op :: Int.in(0, 31)):
    implements Operand
){
  The operation of a prefetch (@tt{prfm} or @tt{prfum}),
  which prints by name (such as @tt{pldl1keep}) if it has
  one, and otherwise as an immediate (such as @tt{#0x1f}).
  SVE's prefetches use @rhombus(SVEPrefetch, ~class)
  instead.
}
