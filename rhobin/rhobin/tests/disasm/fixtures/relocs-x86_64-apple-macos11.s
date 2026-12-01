# Relocations of the kinds that rhobin/disasm maps to instruction fields and
# data for Mach-O x86-64.
.section __TEXT,__text,regular,pure_instructions
.globl _f
_f:
call _sym
call _sym+3
jmp _sym
leaq _sym(%rip), %rax
leaq _sym+8(%rip), %rax
movl $5, _sym(%rip)
movl $5, _sym+8(%rip)
movb $5, _sym+3(%rip)
movw $5, _sym(%rip)
movq _sym@GOTPCREL(%rip), %rax
pushq _sym@GOTPCREL(%rip)
movq _tls@TLVP(%rip), %rdi
leaq Lstr(%rip), %rax
movl $5, Lstr(%rip)
leaq Lstr+2(%rip), %rax
movabsq $_sym, %rax
movabsq $_sym+8, %rax
movabsq $Lstr, %rax
leaq _g(%rip), %rax
leaq Lafter(%rip), %rax
call _local
_local: ret
Lafter: ret
.section __TEXT,__cstring,cstring_literals
La: .asciz "abc"
Lstr: .asciz "xyz"
.section __DATA,__data
_g: .quad 0
.quad _sym
.quad _sym+8
.long _sym
.quad _f - _g
.long _f - .
.quad Lstr - _g
.long ___gxx_personality_v0@GOTPCREL+4
.quad La
.quad Lstr
.quad _f+4
.quad Lafter
.subsections_via_symbols
