# Relocations against named local symbols, which GNU's assembler leaves in
# many places where LLVM's would use the symbols' sections; assembled with
# `llvm-mc -reloc-section-sym=internal`, which keeps them in the same way.
# Some of them LLVM's assembler keeps by default, and some need `.reloc`.
.text
.globl f
f:
call local_fn
call local_fn@PLT
jmp local_fn
leaq local_var(%rip), %rax
movl local_var+8(%rip), %eax
movq local_var@GOTPCREL(%rip), %rax
leaq local_str0(%rip), %rax
leaq local_str+2(%rip), %rax
movl $local_var, %eax
movabsq $local_fn+4, %rax
ret
.section .text.other,"ax",@progbits
local_fn:
ret
.data
local_var:
.long 1, 2, 3
.quad local_var
.quad local_fn+4
.long local_var-.
.quad local_str
.quad local_str+1
.section .rodata.str1.1,"aMS",@progbits,1
local_str0:
.asciz "hi"
local_str:
.asciz "hello"
