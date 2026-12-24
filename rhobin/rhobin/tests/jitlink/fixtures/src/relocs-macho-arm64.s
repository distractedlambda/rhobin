// Every arm64 Mach-O relocation that LLVM's assembler produces and that
// `ld64.lld` accepts, each at a label of its own. Addends of instructions are
// in ADDEND relocations. `macho.rhm` lists where each one should lead.

        .section __TEXT,__text,regular,pure_instructions
        .globl _code, _bl_local, _b_ext, _bl_ext, _page_ext, _page_local, _load_q, _load_b, _got_load
        .p2align 2
_code:
        nop
_bl_local:
        bl Lother
_b_ext:
        b _ext+8
_bl_ext:
        bl _ext
_page_ext:
        adrp x0, _ext@PAGE+8192
        add x0, x0, _ext@PAGEOFF+12
_page_local:
        adrp x0, Ldatum@PAGE+4096
        ldr x0, [x0, Ldatum@PAGEOFF+8]
_load_q:
        adrp x0, Ldatum@PAGE
        ldr q0, [x0, Ldatum@PAGEOFF]
_load_b:
        adrp x0, Ldatum@PAGE
        ldrb w0, [x0, Ldatum@PAGEOFF+3]
_got_load:
        adrp x0, _ext@GOTPAGE
        ldr x0, [x0, _ext@GOTPAGEOFF]

        .section __TEXT,__other,regular,pure_instructions
        .globl _after_other
        .p2align 2
        nop
Lother: ret
_after_other:
        nop

        .data
        .globl _after_datum, _pointer_local, _pointer_ext, _difference, _difference32, _symbols
        .globl _got_pointer
        .p2align 4
        .quad 0, 0
Ldatum: .quad 1, 2
_after_datum:
_pointer_local:
        .quad Ldatum+8
_pointer_ext:
        .quad _ext-4
_difference:
        .quad Ldatum-_code
_difference32:
        .long Ldatum-_code+1
_symbols:
        .quad _after_other-_code-1
_got_pointer:
        .long _ext@GOT-.

// Common symbols, of which only the last states its alignment.
        .comm _common1,1
        .comm _common24,24
        .comm _common100,100
        .comm _common_huge,100000
        .comm _common_aligned,8,1
