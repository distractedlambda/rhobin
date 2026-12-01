# Relocations of every type that rhobin/disasm maps to an instruction field
# or a data directive for ELF x86-64, plus some that need `.reloc`.
.text
.globl f
f:
call sym
call sym@PLT
jmp sym
je sym
call local
movq sym@GOTPCREL(%rip), %rax
movl sym@GOTPCREL(%rip), %eax
call *sym@GOTPCREL(%rip)
leaq sym(%rip), %rax
leaq sym+8(%rip), %rax
movl $5, sym(%rip)
movb $5, sym+3(%rip)
cmpq $7, sym(%rip)
leaq .Ld+4(%rip), %rax
movabsq $sym, %rax
movabsq $sym+8, %rax
movl $sym, %eax
movq $sym, %rax
movl sym(,%rax,4), %eax
movl sym+12(%rbx), %eax
addl $sym, sym2(%rip)
data16 leaq tls@TLSGD(%rip), %rdi
data16 data16 rex64 call __tls_get_addr@PLT
leaq tls@TLSLD(%rip), %rdi
call __tls_get_addr@PLT
leaq tls@DTPOFF(%rax), %rcx
movl tls@DTPOFF+4(%rax), %ecx
movq tls@GOTTPOFF(%rip), %rax
movl %fs:tls@TPOFF, %eax
leaq tls@TPOFF(%rax), %rcx
leaq tls@tlsdesc(%rip), %rax
call *tls@tlscall(%rax)
movabsq $sym@GOTOFF, %rax
movl $sym@SIZE, %eax
movabsq $sym@SIZE, %rax
movw $sym, %ax
local: ret
.data
.Ld: .quad 0
.quad sym
.quad sym+8
.long sym
.short sym
.byte sym
.long sym - .
.quad sym - .
.long tls@DTPOFF
.quad tls@DTPOFF
.quad .Ld+4
.reloc ., R_X86_64_32S, sym
.long 0
.reloc ., R_X86_64_GOTPCREL, sym
.long 0
