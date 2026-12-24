#lang rhombus/scribble/manual

@(import:
    meta_label:
      rhobin/elf/header open
      rhobin/elf/visitor open
      rhombus open)

@title(~tag: "elf-header"){Header Properties}

@docmodule(~open, rhobin/elf/header)

These enumerations are for the arguments of
@rhombus(ObjectVisitor.set_header).

@doc(
  enum Class
  | elf32
  | elf64
  enum ByteOrder
  | little
  | big
){
  An object's word size (@tt{ELFCLASS32} or
  @tt{ELFCLASS64}) and byte order (@tt{ELFDATA2LSB} or
  @tt{ELFDATA2MSB}), respectively.
}

@doc(
  enum OsAbi
  | ~is_a Byte
  | none
  | hpux
  | netbsd
  | gnu
  | hurd
  | solaris
  | aix
  | irix
  | freebsd
  | tru64
  | modesto
  | openbsd
  | openvms
  | nsk
  | aros
  | fenixos
  | cloudabi
  | standalone
){
  An operating system or ABI (@tt{EI_OSABI}), where each
  enumerated symbol corresponds to the @tt{ELFOSABI_}
  constant of the same name (in uppercase).
  Architecture-specific values (@rhombus(64) and up, except
  for @rhombus(#'standalone)) are represented as numbers.
}

@doc(
  enum Machine
  | ~is_a Int.in(0, 0xFFFF)
  | none
  | m32
  | sparc
  | x86
  | m68k
  | m88k
  | i860
  | mips
  | mips_rs3_le
  | ppc
  | ppc64
  | s390
  | spu
  | arm
  | alpha
  | sh
  | sparcv9
  | ia_64
  | x86_64
  | avr
  | xtensa
  | msp430
  | hexagon
  | aarch64
  | cuda
  | amdgpu
  | riscv
  | lanai
  | bpf
  | ve
  | csky
  | loongarch
){
  A machine architecture (@tt{e_machine}), where each
  enumerated symbol corresponds to the @tt{EM_} constant of
  the same name (in uppercase), with the exceptions of
  @rhombus(#'x86) for @tt{EM_386}, @rhombus(#'m68k) for
  @tt{EM_68K}, @rhombus(#'m88k) for @tt{EM_88K}, and
  @rhombus(#'i860) for @tt{EM_860}.
}
