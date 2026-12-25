#lang rhombus/scribble/manual

@(import:
    "../table.rhm" open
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
){
  An object's word size (@tt{ELFCLASS32} or
  @tt{ELFCLASS64}).
}

@doc(
  enum ByteOrder
  | little
  | big
){
  An object's byte order (@tt{ELFDATA2LSB} or
  @tt{ELFDATA2MSB}).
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
  An operating system or ABI (@tt{EI_OSABI}). Each symbol
  stands for the @tt{ELFOSABI_} constant of the same name,
  in uppercase.

  Architecture-specific values (@rhombus(64) and up, except
  for @rhombus(#'standalone)) are numbers.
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
  A machine architecture (@tt{e_machine}). Each symbol
  stands for the @tt{EM_} constant of the same name, in
  uppercase, with these exceptions:

  @table(
    [@elem{Symbol}, @elem{Constant}],
    [@rhombus(#'x86), @tt{EM_386}],
    [@rhombus(#'m68k), @tt{EM_68K}],
    [@rhombus(#'m88k), @tt{EM_88K}],
    [@rhombus(#'i860), @tt{EM_860}],
  )
}
