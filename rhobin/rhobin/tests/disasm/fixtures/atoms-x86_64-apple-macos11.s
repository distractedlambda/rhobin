# Branches without relocations between the atoms of a Mach-O section, as a
# linker's relocatable output has. (LLVM's assembler resolves only those to
# the same atom, so the rest are written as offsets from a label.)
.section __TEXT,__text,regular,pure_instructions
.globl _a
_a:
nop
La: callq La+13 # _b
jmp _a
je Lin
Lin:
Lb: jmp Lb+4 # _b, just after it
nop
nop
.globl _b
_b:
nop
jmp _b
Lc: jmp Lc-17 # _a
.globl _c
.alt_entry _c
_c:
nop
jmp _b
jmp _c
jne Lend
callq _c
Lend:
.section __TEXT,__other,regular,pure_instructions
_d:
Ld: jmp Ld
