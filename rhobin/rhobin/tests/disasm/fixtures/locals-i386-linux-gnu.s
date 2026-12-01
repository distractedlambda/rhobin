# Relocations against named local symbols, which GNU's assembler leaves in
# many places where LLVM's would use the symbols' sections; assembled with
# `llvm-mc -reloc-section-sym=internal`, which keeps them in the same way.
# Some of them LLVM's assembler keeps by default, and some need `.reloc`.
.text
.globl f
f:
call local_fn
call local_fn@PLT
movl local_var@GOTOFF(%ebx), %eax
movl local_cst@GOTOFF(%ebx), %eax
movl local_cst+4@GOTOFF(%ebx), %eax
movl local_var@GOT(%ebx), %eax
movl $local_var, %eax
movl local_var+4, %eax
ret
.section .text.other,"ax",@progbits
local_fn:
ret
.data
local_var:
.long 1
.long local_var
.long local_fn-.
.long local_cst+4
.section .rodata.cst8,"aM",@progbits,8
local_cst:
.quad 5
