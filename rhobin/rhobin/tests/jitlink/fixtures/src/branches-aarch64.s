// AArch64 references between sections that C code seldom produces, each in a
// function returning a value that shows whether it worked.

        .section .rodata.aux, "a"
        .p2align 4
vec:    .xword 0x1122334455667788, 0

        .section .text.aux, "ax"
        .p2align 2
aux_word:
        .word 12
aux_literal:
        .word 30
add_thousand:
        add w0, w0, #1000
        ret

        .text
        .p2align 2

// 12 + 30, via ADR (ADR_PREL_LO21) and LDR (literal) (LD_PREL_LO19).
        .globl asm_load
asm_load:
        adr x1, aux_word
        ldr w0, [x1]
        ldr w2, aux_literal
        add w0, w0, w2
        ret

// x + 1000 if x is nonzero, via B.NE (CONDBR19); otherwise 7.
        .globl asm_cond
asm_cond:
        cmp w0, #0
        b.ne add_thousand
        mov w0, #7
        ret

// x + 1000 if x is even, via TBZ (TSTBR14); otherwise 1.
        .globl asm_test_bit
asm_test_bit:
        tbz w0, #0, add_thousand
        mov w0, #1
        ret

// The address of `table`, via MOVZ and MOVK (MOVW_UABS_G3 through G0_NC).
        .globl asm_movw
asm_movw:
        movz x0, #:abs_g3:table
        movk x0, #:abs_g2_nc:table
        movk x0, #:abs_g1_nc:table
        movk x0, #:abs_g0_nc:table
        ret

// The low half of `vec`, via a 128-bit load (LDST128_ABS_LO12_NC).
        .globl asm_vec
asm_vec:
        adrp x1, vec
        ldr q0, [x1, :lo12:vec]
        fmov x0, d0
        ret

// The address of `table`, via the GOT (ADR_GOT_PAGE and LD64_GOT_LO12_NC).
        .globl asm_got
asm_got:
        adrp x0, :got:table
        ldr x0, [x0, :got_lo12:table]
        ret

// The address of `table`, via a 64-bit pointer (ABS64).
        .globl asm_pointer
asm_pointer:
        adrp x0, table_pointer
        ldr x0, [x0, :lo12:table_pointer]
        ret

// The address of `aux_word`, via 32- and 64-bit offsets (PREL32, PREL64).
        .globl asm_offsets
asm_offsets:
        adrp x0, offsets
        add x0, x0, :lo12:offsets
        ldrsw x1, [x0]
        add x1, x0, x1
        ldr x2, [x0, #8]
        add x2, x0, x2
        add x2, x2, #8
        cmp x1, x2
        csel x0, x1, xzr, eq
        ret

        .data
        .p2align 3
table_pointer:
        .xword table
offsets:
        .word aux_word - .
        .word 0
        .xword aux_word - .
