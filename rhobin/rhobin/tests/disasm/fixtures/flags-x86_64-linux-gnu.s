# Sections with flags and types that few objects have, and with the names of
# sections that LLVM's assembler defines itself but with other flags, types,
# or entry sizes (which it accepts only with a `unique` ID).
.section .text,"awx",@progbits,unique,1
nop
call .text.x
.section .data,"a",@progbits,unique,2
.quad .bss
.section .bss,"awx",@nobits,unique,3
.zero 10
.section .debug_info,"0x800",@progbits,unique,4
.long 1
.section .debug_str,"0x830",@progbits,1,unique,5
.asciz "x"
.section .debug_line_str,"",@progbits,unique,6
.long 2
.section .rodata.cst8,"aM",@progbits,8
.quad 3
.section .rodata.cst16,"a",@progbits,unique,7
.quad 3
.section .rodata,"aMS",@progbits,1,unique,8
.asciz "abc"
.section .debug_str.dwo,"eMS",@progbits,1
.asciz "abc"
.section .debug_info.dwo,"e",@progbits
.long 9
.section .eh_frame,"aw",@unwind,unique,9
.long 0
.section .foo,"0x300142",@progbits
.long 0
.section .sframe,"a",@0x6ffffff4
.long 0
.section .a1,"",@llvm_odrtab
.long 0
.section .a2,"",@llvm_jt_sizes
.long 0
.section .a3,"",@llvm_cfi_jump_table,8
.long 0
.section .a4,"",@llvm_call_graph
.long 0
.section .a5,"",@0x6fff4c06
.long 0
.section .a6,"",@0x6ffffff5
.long 0
.section .a7,"",@0x70000003
.long 0
.section .lbig,"awl",@nobits
.zero 4
.section .gz,"0xa12",@progbits,4,grp,comdat
.long 7
.section .text.x,"ax",@progbits
ret
