# Sections of stubs (with instructions, and without attributes) and symbol
# pointers, with their indirect symbols.
.macosx_version_min 10, 7, 1 sdk_version 10, 7
.text
_f:
calll L_g$stub
calll L_h$stub
ret
.section __IMPORT,__jump_table,symbol_stubs,self_modifying_code+pure_instructions,5
L_g$stub:
.indirect_symbol _g
hlt
hlt
hlt
hlt
hlt
L_h$stub:
.indirect_symbol _h
hlt
hlt
hlt
hlt
hlt
.section __TEXT,__symbol_stub1,symbol_stubs,none,6
.indirect_symbol _h
jmpl *L_h$lazy_ptr
.indirect_symbol _g
jmpl *L_g$lazy_ptr
.section __DATA,__la_symbol_ptr,lazy_symbol_pointers
L_h$lazy_ptr:
.indirect_symbol _h
.long _f
L_g$lazy_ptr:
.indirect_symbol _g
.long _f
