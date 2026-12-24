# Sections of stubs and symbol pointers with their indirect symbols, and
# data regions in code.
.build_version macos, 11, 2, 1 sdk_version 12, 0
.section __TEXT,__text,regular,pure_instructions
_f:
bl _g
b.ne Lx
ret
_k:
ret
Lx:
ret
.data_region jt32
.long 1
.end_data_region
ret
.data_region
.byte 1,2,3
.end_data_region
.p2align 2
nop
.section __TEXT,__stubs,symbol_stubs,pure_instructions,12
.indirect_symbol _g
adrp x16, _p@PAGE
ldr x16, [x16, _p@PAGEOFF]
br x16
.indirect_symbol _h
adrp x16, _p2@PAGE
ldr x16, [x16, _p2@PAGEOFF]
br x16
.section __DATA,__la,lazy_symbol_pointers
.p2align 3
.indirect_symbol _g
_p:
.quad _f
.indirect_symbol _h
_p2:
.quad _k
