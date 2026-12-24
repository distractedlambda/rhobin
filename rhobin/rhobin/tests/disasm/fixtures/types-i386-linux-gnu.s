# Relocations that LLVM's assembler wouldn't make for the expressions that
# they stand for (as other assemblers and older versions do): it would choose
# another type for the instruction, or compute the value itself. Each is
# given by a `.reloc` directive, since that's the only way to have it.
.text
.globl f
f:
# To this section.
.byte 0xe8, 0xfc, 0xff, 0xff, 0xff
.reloc .-4, R_386_PC32, .text
.byte 0xe8, 0xfc, 0xff, 0xff, 0xff
.reloc .-4, R_386_PC32, here
here:
# Not relaxable, although the instruction is one that could be.
.byte 0x8b, 0x83, 0, 0, 0, 0
.reloc .-4, R_386_GOT32, ext
# Relaxable, although the instruction isn't one that could be.
.byte 0x8d, 0x83, 0, 0, 0, 0
.reloc .-4, R_386_GOT32X, ext
# The GOT's symbol, without the type that it has.
.byte 0x81, 0xc3, 0, 0, 0, 0
.reloc .-4, R_386_32, _GLOBAL_OFFSET_TABLE_
.byte 0xe8, 0xfc, 0xff, 0xff, 0xff
.reloc .-4, R_386_PC32, _GLOBAL_OFFSET_TABLE_
ret
.data
# From data to its own section.
var:
.long 0
.long 0
.reloc .-4, R_386_PC32, var
.long 4
.reloc .-4, R_386_PC32, .data
