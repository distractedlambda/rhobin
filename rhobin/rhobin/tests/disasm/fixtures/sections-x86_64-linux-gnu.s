# Sections and symbols with the attributes that rhobin/disasm's assembly has
# to reproduce for ELF: flags, types, entry sizes, groups, linked-to
# sections, sections that share a name, and symbols' bindings, types,
# sizes, and visibilities.
.file "sections.c"
.text
.globl f
.type f, @function
f:
.Lfunc_begin:
call .Lother1
call .Lother2
jmp .Lother2+1
je .Lother2
leaq .Lother2+1(%rip), %rax
ret
.size f, .-f
# Sections that share a name, some with the same group or linked-to section.
.section .text.other,"ax",@progbits,unique,1
.Lother1: nop
ret
.section .text.other,"ax",@progbits,unique,2
nop
.Lother2: nop
ret
.section .text.other,"axG",@progbits,g1,comdat
.weak g1
.type g1, @function
g1: jmp f
.section .text.other,"axG",@progbits,g1,comdat,unique,3
g1.cold: ud2
.section .text.other,"axG",@progbits,g2
g2: ret
.section .rodata.other,"a",@progbits,unique,4
.quad .Lother2
.section .rodata.other,"aG",@progbits,g1,comdat
.quad g1
.section .data.linked,"aGo",@progbits,f,g1,comdat
.quad .Lother1
.section .meta,"o",@progbits,.text
.quad .text
.section .meta,"o",@progbits,.Lother2
.quad 1
.section .meta,"o",@progbits,.Lother2,unique,5
.quad 2
.section .meta,"o",@progbits,0
.quad 3
.section .meta.group,"aGoM",@note,4,g1,g1,comdat
.long 4
# Other flags and types.
.section .retained,"awR",@progbits
.long 1
.section .excluded,"e",@progbits
.long 1
.section .lrodata,"al",@progbits
.long 1
.section .init_array.5,"aw",@init_array
.quad f
.section .preinit_array,"aw",@preinit_array
.quad f
.section .note.x,"",@note
.long 0
.section .custom,"a",@0x70000099
.long 0
.section .str16,"aMS",@progbits,2
.balign 2
.Lwide: .short 97, 0
.section .cst16,"aM",@progbits,16
.balign 16
.zero 16
.section .tdata,"awT",@progbits
.balign 8
.type tv, @object
tv: .quad 5
.size tv, 8
.section .tbss,"awT",@nobits
.globl tz
tz: .zero 12
.section .bss.a,"aw",@nobits
.zero 100
.balign 32
zb: .zero 1
.section .empty,"a",@progbits
.p2align 5
.section .stab,"",@progbits
.asciz "x"
# Symbols.
.data
.globl h1, h2, h3, uniq, notyped
.hidden h1
.protected h2
.internal h3
.type h1, @object
.type uniq, @gnu_unique_object
h1: .long 1
.size h1, 4
h2: h2alias: .long 2
h3: .long 3
uniq: .long 4
.size uniq, 4
.weak weak_data
.type weak_data, @object
weak_data: .long 5
notyped: .size notyped, 0
.type ifn, @gnu_indirect_function
.text
ifn: ret
.size ifn, 1
.globl end_label
end_label:
.data
.quad ifn
.long ifn-.
.comm com, 24, 16
.comm hcom, 1, 1
.hidden hcom
.local lcom
.comm lcom, 40, 8
.weak undef_weak
.hidden undef_hidden
.globl undef_typed
.type undef_typed, @function
.type undef_tls, @tls_object
.quad undef_weak, undef_hidden, undef_typed, undef_notype
.set abs1, 0x1234
.globl abs2
.set abs2, -1
.type abs2, @object
abs3 = 0xffffffff80000000
.quad abs2
# Relocations that no bytes hold.
.section .text.end,"ax",@progbits
nop
.reloc ., R_X86_64_NONE, f
.section .data.end,"aw",@progbits
.long 1
.reloc ., R_X86_64_NONE, f+4
.reloc .+4, R_X86_64_NONE, undef_notype
