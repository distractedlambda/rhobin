# Relocations of every form that rhobin/disasm maps to an instruction field
# or a data directive for Mach-O 32-bit x86: GENERIC_RELOC_VANILLA (external,
# section-relative, and scattered), SECTDIFF and LOCAL_SECTDIFF pairs, and
# GENERIC_RELOC_TLV; and indirect symbols.
.text
.globl _f
_f:
calll _ext
calll _ext+8
calll _g
calll _g+4
jmp _ext
movl _ext, %eax
movl _ext+4, %eax
movl _var, %eax
movl _var+8, %eax
movl $_var+8, %eax
calll L0$pb
L0$pb:
popl %ecx
movl _var-L0$pb(%ecx), %eax
movl _lvar-L0$pb(%ecx), %eax
movl _lvar+4-L0$pb(%ecx), %eax
leal _str-L0$pb(%ecx), %eax
movl L_ext$non_lazy_ptr-L0$pb(%ecx), %eax
movl _ext_tls@TLVP, %eax
movl _ext_tls@TLVP-L0$pb(%ecx), %eax
retl
.section __TEXT,__other,regular,pure_instructions
_g: retl
nop
.data
.globl _var
_var: .long 1, 2, 3
_lvar: .long 4, 5
.long _ext
.long _ext+4
.long _var
.long _var+4
.long _g
.long _lvar-_f
.long _var-_f
.long _lvar+4-_f
.section __IMPORT,__pointers,non_lazy_symbol_pointers
L_ext$non_lazy_ptr:
.indirect_symbol _ext
.long 0
L_lvar$non_lazy_ptr:
.indirect_symbol _lvar
.long _lvar
.cstring
_str: .asciz "hi"
.subsections_via_symbols
