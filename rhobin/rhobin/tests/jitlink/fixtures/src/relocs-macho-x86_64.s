// Every x86-64 Mach-O relocation that LLVM's assembler produces, each at a
// label of its own. References to `L` labels are relative to their section
// (as long as no symbol precedes them in it), and others to a symbol. `macho.rhm` lists where each one should lead.

        .section __TEXT,__text,regular,pure_instructions
        .globl _code, _call_local, _jmp_local, _call_ext, _jmp_ext, _lea_ext, _lea_local
        .globl _movb_ext, _movb_local, _movw_ext, _movw_local, _movl_ext, _movl_local
        .globl _got_load, _got_push
_code:
        nop
_call_local:
        callq Lother
_jmp_local:
        jmp Lother+3
_call_ext:
        callq _ext
_jmp_ext:
        jmp _ext-8
_lea_ext:
        leaq _ext+16(%rip), %rax
_lea_local:
        leaq Ldatum-4(%rip), %rax
// Immediates after the relocated field (SIGNED_1, SIGNED_2, and SIGNED_4).
_movb_ext:
        movb $0x12, _ext(%rip)
_movb_local:
        movb $0x12, Ldatum+4(%rip)
_movw_ext:
        movw $0x1234, _ext+2(%rip)
_movw_local:
        movw $0x1234, Ldatum(%rip)
_movl_ext:
        movl $0x12345678, _ext(%rip)
_movl_local:
        movl $0x12345678, Ldatum+8(%rip)
_got_load:
        movq _ext@GOTPCREL(%rip), %rax
_got_push:
        pushq _ext@GOTPCREL(%rip)

        .section __TEXT,__other,regular,pure_instructions
        .globl _after_other
        nop
Lother: retq
        .byte 0, 0
_after_other:
        nop

        .data
        .globl _after_datum, _pointer_local, _pointer_ext, _difference, _difference32, _symbols
        .globl _got_pointer
        .quad 0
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
        .long _ext@GOTPCREL+4

// Common symbols, of which only the last states its alignment.
        .comm _common1,1
        .comm _common24,24
        .comm _common100,100
        .comm _common_huge,100000
        .comm _common_aligned,8,1
