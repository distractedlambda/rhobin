# Relocations that LLVM's assembler wouldn't make for the expressions that
# they stand for (as other assemblers and older versions do): it would choose
# another type for the instruction, or compute the value itself. Each is
# given by a `.reloc` directive, since that's the only way to have it.
.text
.globl f
f:
# Branches with PC32 instead of PLT32 (a `jmp` and a `je` as bytes, so that
# they aren't relaxed).
call .+5
.reloc .-4, R_X86_64_PC32, ext-4
.byte 0xe9, 0, 0, 0, 0
.reloc .-4, R_X86_64_PC32, ext-4
.byte 0x0f, 0x84, 0, 0, 0, 0
.reloc .-4, R_X86_64_PC32, ext-4
# To this section.
call .+5
.reloc .-4, R_X86_64_PC32, .text-4
call .+5
.reloc .-4, R_X86_64_PC32, here-4
here:
leaq (%rip), %rax
.reloc .-4, R_X86_64_PC32, here-4
# Not relaxable, although the instructions are ones that could be.
movq (%rip), %rax
.reloc .-4, R_X86_64_GOTPCREL, ext-4
callq *(%rip)
.reloc .-4, R_X86_64_GOTPCREL, ext-4
# Relaxable, although the instruction isn't one that could be.
leaq (%rip), %rax
.reloc .-4, R_X86_64_GOTPCRELX, ext-4
# Zero-extended instead of sign-extended, and the other way around.
movq $0, %rax
.reloc .-4, R_X86_64_32, ext
movl $0, %eax
.reloc .-4, R_X86_64_32S, ext
# The GOT's symbol, without the types that it has.
leaq (%rip), %rax
.reloc .-4, R_X86_64_PC32, _GLOBAL_OFFSET_TABLE_-4
movl $0, %eax
.reloc .-4, R_X86_64_32, _GLOBAL_OFFSET_TABLE_
ret
.data
# From data to its own section.
var:
.long 0
.long 0
.reloc .-4, R_X86_64_PC32, var
.long 0
.reloc .-4, R_X86_64_PC32, .data+4
