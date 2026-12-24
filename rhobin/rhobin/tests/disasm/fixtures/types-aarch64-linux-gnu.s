// Relocations that LLVM's assembler wouldn't make for the expressions that
// they stand for (as other assemblers and older versions do): it would
// encode the instruction differently, or compute the value itself. Each is
// given by a `.reloc` directive, since that's the only way to have it.
.text
.globl f
f:
// To this section.
bl .
.reloc .-4, R_AARCH64_CALL26, .text+4
here:
cbz x0, .
.reloc .-4, R_AARCH64_CONDBR19, here
tbz x0, #1, .
.reloc .-4, R_AARCH64_TSTBR14, here
adr x0, .
.reloc .-4, R_AARCH64_ADR_PREL_LO21, here
ldr x0, .
.reloc .-4, R_AARCH64_LD_PREL_LO19, here
ldr x0, .
.reloc .-4, R_AARCH64_GOT_LD_PREL19, here
ldr x0, .
.reloc .-4, R_AARCH64_TLSIE_LD_GOTTPREL_PREL19, here
// (Computed only by the linker, since it depends on the page.)
adrp x0, 0
.reloc .-4, R_AARCH64_ADR_PREL_PG_HI21, here
// Signed groups, for which it would make the `movz` a `movn`.
movz x0, #0, lsl #32
.reloc .-4, R_AARCH64_TLSLE_MOVW_TPREL_G2, tls
movz x0, #0, lsl #16
.reloc .-4, R_AARCH64_TLSLE_MOVW_TPREL_G1, tls
// Not the group for the shift.
movz x0, #0, lsl #16
.reloc .-4, R_AARCH64_MOVW_UABS_G0, ext
// Not shifted, as it would be.
add x0, x0, #0
.reloc .-4, R_AARCH64_TLSLE_ADD_TPREL_HI12, tls
add x0, x0, #0, lsl #12
.reloc .-4, R_AARCH64_TLSLE_ADD_TPREL_HI12, tls
ldr x0, .
.reloc .-4, R_AARCH64_TLSDESC_LD_PREL19, tls
ret
.data
// From data to its own section.
var:
.word 0
.word 0
.reloc .-4, R_AARCH64_PREL32, var
.word 0
.reloc .-4, R_AARCH64_PREL32, .data+4
.section .tdata,"awT",@progbits
.globl tls
tls:
.xword 0
