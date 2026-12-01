; Relocations of the kinds that rhobin/disasm maps to instruction fields and
; data for Mach-O arm64.
.section __TEXT,__text,regular,pure_instructions
.globl _f
_f:
bl _sym
b _sym+8
adrp x0, _sym@PAGE
add x0, x0, _sym@PAGEOFF
adrp x0, _sym+16@PAGE
add x0, x0, _sym+16@PAGEOFF
ldrb w0, [x0, _sym@PAGEOFF]
ldrh w0, [x0, _sym@PAGEOFF]
ldr w0, [x0, _sym@PAGEOFF]
ldr x0, [x0, _sym+8@PAGEOFF]
ldr q0, [x0, _sym@PAGEOFF]
adrp x0, _sym@GOTPAGE
ldr x0, [x0, _sym@GOTPAGEOFF]
adrp x0, _tls@TLVPPAGE
ldr x0, [x0, _tls@TLVPPAGEOFF]
adrp x0, Lstr@PAGE
add x0, x0, Lstr@PAGEOFF
adrp x0, l_str@PAGE
add x0, x0, l_str@PAGEOFF
adrp x1, _g@PAGE
ldr x1, [x1, _g@PAGEOFF]
bl _local
_local: ret
.section __TEXT,__cstring,cstring_literals
La: .asciz "abc"
Lstr: .asciz "xyz"
l_str: .asciz "q"
.section __DATA,__data
_g: .quad 0
.quad _sym
.quad _sym+8
.long _sym
.quad _sym - _g
.long _sym - .
.long _sym@GOT - .
.quad La
.quad Lstr
.quad _f+4
.quad _local
.subsections_via_symbols
