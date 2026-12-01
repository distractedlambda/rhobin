# Relocations of every type that rhobin/disasm maps to an instruction field
# or a data directive for ELF i386 (whose relocations are REL).
.text
.globl f
f:
calll sym
calll sym@PLT
jmp sym
je sym
calll local
.L0:
popl %ebx
addl $_GLOBAL_OFFSET_TABLE_+(.-.L0), %ebx
popl %eax
addl $_GLOBAL_OFFSET_TABLE_+(.-.L0), %eax
movl sym@GOT(%ebx), %eax
pushl sym@GOT(%ebx)
movl sym@GOTOFF(%ebx), %eax
leal .Ld@GOTOFF+4(%ebx), %eax
movl $sym, %eax
movl $sym+8, %eax
movl sym, %eax
movl sym+12(,%ecx,4), %eax
movw $sym, %ax
leal tls@tlsgd(,%ebx,1), %eax
calll ___tls_get_addr@PLT
leal tls@tlsldm(%ebx), %eax
leal tls@dtpoff(%eax), %ecx
movl tls@indntpoff, %eax
movl tls@gotntpoff(%ebx), %eax
movl %gs:tls@ntpoff, %eax
movl tls@gottpoff(%ebx), %eax
movl $tls@tpoff, %eax
local: retl
.data
.Ld: .long 0
.long sym
.long sym+8
.short sym
.byte sym
.long sym - .
.long sym@GOTOFF
.long tls@dtpoff
.long .Ld + 4
