// Relocations of every type that rhobin/disasm maps to an instruction field
// or a data directive for ELF AArch64, plus some that need `.reloc`.
.text
.globl f
f:
adrp x0, sym
adrp x0, :pg_hi21_nc:sym
adr x0, sym
add x0, x0, :lo12:sym
ldrb w0, [x0, :lo12:sym]
ldrh w0, [x0, :lo12:sym]
ldr w0, [x0, :lo12:sym]
ldr x0, [x0, :lo12:sym]
ldr q0, [x0, :lo12:sym]
b sym
bl sym
b.eq sym
cbz x0, sym
tbz x0, #3, sym
ldr x0, sym
movz x0, #:abs_g0:sym
movk x0, #:abs_g0_nc:sym
movz x0, #:abs_g1:sym
movk x0, #:abs_g1_nc:sym
movz x0, #:abs_g2:sym
movk x0, #:abs_g2_nc:sym
movz x0, #:abs_g3:sym
movz x0, #:abs_g0_s:sym
movz x0, #:abs_g1_s:sym
movz x0, #:abs_g2_s:sym
movz x0, #:prel_g0:sym
movk x0, #:prel_g0_nc:sym
movz x0, #:prel_g1:sym
movk x0, #:prel_g1_nc:sym
movz x0, #:prel_g2:sym
movk x0, #:prel_g2_nc:sym
movz x0, #:prel_g3:sym
adrp x0, :got:sym
ldr x0, [x0, :got_lo12:sym]
ldr x0, [x0, :gotpage_lo15:sym]
ldr x0, :got:sym
movz x0, #:dtprel_g2:sym
movz x0, #:dtprel_g1:sym
movk x0, #:dtprel_g1_nc:sym
movz x0, #:dtprel_g0:sym
movk x0, #:dtprel_g0_nc:sym
add x0, x0, #:dtprel_hi12:sym, lsl #12
add x0, x0, :dtprel_lo12:sym
add x0, x0, :dtprel_lo12_nc:sym
ldrb w0, [x0, :dtprel_lo12:sym]
ldrh w0, [x0, :dtprel_lo12_nc:sym]
ldr w0, [x0, :dtprel_lo12:sym]
ldr x0, [x0, :dtprel_lo12_nc:sym]
ldr q0, [x0, :dtprel_lo12:sym]
movz x0, #:gottprel_g1:sym
movk x0, #:gottprel_g0_nc:sym
adrp x0, :gottprel:sym
ldr x0, [x0, :gottprel_lo12:sym]
ldr x0, :gottprel:sym
movz x0, #:tprel_g2:sym
movz x0, #:tprel_g1:sym
movk x0, #:tprel_g1_nc:sym
movz x0, #:tprel_g0:sym
movk x0, #:tprel_g0_nc:sym
add x0, x0, #:tprel_hi12:sym, lsl #12
add x0, x0, :tprel_lo12:sym
add x0, x0, :tprel_lo12_nc:sym
ldrb w0, [x0, :tprel_lo12:sym]
ldrh w0, [x0, :tprel_lo12_nc:sym]
ldr w0, [x0, :tprel_lo12:sym]
ldr x0, [x0, :tprel_lo12_nc:sym]
ldr q0, [x0, :tprel_lo12:sym]
ldr x0, :tlsdesc:sym
adrp x0, :tlsdesc:sym
ldr x1, [x0, :tlsdesc_lo12:sym]
add x0, x0, :tlsdesc_lo12:sym
.tlsdesccall sym
blr x1
adrp x0, sym+0x10
add x0, x0, :lo12:sym+0x10
adrp x0, .Ld+8
add x0, x0, :lo12:.Ld+8
bl local
local: ret
.data
.Ld: .xword 0
.xword sym
.word sym
.hword sym
.xword sym - .
.word sym - .
.hword sym - .
.xword .Ld + 4
.reloc ., R_AARCH64_PLT32, sym
.word 0
.text
.reloc ., R_AARCH64_TLSGD_ADR_PAGE21, sym
adrp x0, 0
.reloc ., R_AARCH64_TLSLD_ADD_LO12_NC, sym+4
add x0, x0, #0
