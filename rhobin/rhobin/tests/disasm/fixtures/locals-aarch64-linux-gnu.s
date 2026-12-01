// Relocations against named local symbols, which GNU's assembler leaves in
// some places where LLVM's would use the symbols' sections; assembled with
// `llvm-mc -reloc-section-sym=internal`, which keeps them in the same way.
// Some of them LLVM's assembler keeps by default, and some need `.reloc`.
.text
.globl f
f:
bl local_fn
b local_fn
adrp x0, local_var
add x0, x0, :lo12:local_var
ldr x1, [x0, :lo12:local_var+8]
adrp x0, :got:local_var
ldr x0, [x0, :got_lo12:local_var]
adrp x2, local_str+3
add x2, x2, :lo12:local_str+3
adrp x3, local_str
add x3, x3, :lo12:local_str
movz x3, #:abs_g1:local_var
movk x3, #:abs_g0_nc:local_var
ret
.section .text.other,"ax",@progbits
local_fn:
ret
.data
local_var:
.xword 1
.xword local_var
.xword local_fn+4
.word local_fn-.
.xword local_str+1
.section .rodata.str1.1,"aMS",@progbits,1
local_str:
.asciz "hello"
