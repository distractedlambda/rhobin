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
){
  A system register of @tt{mrs} or @tt{msr} (or of @tt{mrrs}
  or @tt{msrr}), as identified by its encoding. The
  @rhombus(write) argument says whether the instruction
  writes it (@tt{msr} or @tt{msrr}) rather than reads it.

  It prints by its @rhombus(SysReg.name) if it has one
  (@tt{tpidr_el0}), and otherwise in the generic form that
  spells out its fields (@tt{s3_0_c15_c2_0}), which LLVM
  accepts for every register.

  An @rhombus(op0) of 0 or 1 does not identify a system
  register. LLVM decodes otherwise-unallocated instructions
  with such encodings as @tt{mrs} and @tt{msr}, however, and
  so does this library.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      SysReg(3, 3, 13, 0, 2).to_string()
      SysReg(3, 0, 15, 2, 0).to_string()
  )
}

@doc(
  property (reg :: SysReg).encoding :: Int
){
  The 16-bit number @tt{op0:op1:CRn:CRm:op2}, with
  @rhombus(op0, ~datum) in the two most significant bits and
  @rhombus(op2, ~datum) in the three least.

  This is how the Arm Architecture Reference Manual numbers
  system registers, and what bits 20 through 5 of @tt{mrs}
  and @tt{msr} hold.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      SysReg(3, 3, 13, 0, 2).encoding
  )
}

@doc(
  property (reg :: SysReg).name :: maybe(String)
){
  The register's name, or @rhombus(#false) if it has none.

  The names come from a table of common registers, which is
  far from complete. A register that can only be read has no
  name if @rhombus(reg) is for a write, and vice versa,
  since LLVM refuses such names.

  @examples(
    ~eval: aarch64_eval
    ~repl:
      SysReg(3, 3, 13, 0, 2).name
      SysReg(3, 0, 15, 2, 0).name
  )
}

@doc(
  class PState(field :: Symbol):
    implements Operand
){
  A field of @tt{PSTATE} that @tt{msr} (immediate) writes,
  which prints as its name. Examples are
  @rhombus(#'daifset), @rhombus(#'spsel), and
  @rhombus(#'svcrsm).
}

@doc(
  class CReg(number :: Int.in(0, 15)):
    implements Operand
){
  A @tt{CRn} or @tt{CRm} operand of @tt{sys} or @tt{sysl},
  or of one of their relatives (@tt{c7}).
}

@doc(
  class Barrier(
    option :: Int.in(0, 15),
    ~nxs: nxs :: Boolean = #false,
  ):
    implements Operand
){
  The option of a barrier (@tt{dmb}, @tt{dsb}, or @tt{isb}).

  It prints by name if it has one (@tt{ish}), and otherwise
  as an immediate (@tt{#0x4}). The only option of @tt{isb}
  is @tt{sy}. Its reserved ones decode as
  @rhombus(Imm, ~class)s, since the names of the other
  barriers' options do not apply to it.

  If @rhombus(nxs) is true, it is instead the option of the
  nXS form of @tt{dsb} (@tt{ishnxs}), and @rhombus(option)
  must be 3, 7, 11, or 15.
}

@doc(
  class Prefetch(op :: Int.in(0, 31)):
    implements Operand
){
  The operation of a prefetch (@tt{prfm} or @tt{prfum}).
  SVE's prefetches use @rhombus(SVEPrefetch, ~class)
  instead.

  It prints by name if it has one (@tt{pldl1keep}), and
  otherwise as an immediate (@tt{#0x1f}).
}
