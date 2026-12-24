# Sections of every type and with every attribute, and symbols with every
# attribute, that rhobin/disasm's assembly has to reproduce for Mach-O; the
# same for each target, but for the size of pointers.
.section __TEXT,__text,regular,pure_instructions
.globl _plain
.p2align 2
_plain:
nop
.private_extern _hidden
.globl _hidden
_hidden:
nop
.globl _weak
.weak_definition _weak
_weak:
nop
.globl _weakhid
.desc _weakhid, 0x10
.weak_def_can_be_hidden _weakhid
_weakhid:
nop
.globl _alt
.alt_entry _alt
_alt:
nop
.no_dead_strip _kept
_kept:
nop
.cold _coldfn
_coldfn:
nop
.globl _resolver
.symbol_resolver _resolver
_resolver:
nop
_local:
nop
l_private:
nop
.globl _endsym
_endsym:
.weak_reference _weakref
.lazy_reference _lazy
.globl _undef
.section __TEXT,__cstring,cstring_literals
l_str:
.asciz "hello \"there\"\n\\\001"
.asciz ""
_str2:
.asciz "second"
.section __TEXT,__literal4,4byte_literals
.p2align 2
.long 0x3f800000
.section __TEXT,__literal8,8byte_literals
.p2align 3
_lit8:
.quad 0x3ff0000000000000
.section __TEXT,__literal16,16byte_literals
.p2align 4
.quad 1
.quad 2
.section __TEXT,__mycode,regular,pure_instructions+no_dead_strip
nop
# (To the section's end, where the next one starts.)
b Lend
nop
Lend:
.section __TEXT,__StaticInit,regular,pure_instructions
.globl _init
_init:
nop
.section __TEXT,__coalesced,coalesced
.globl _coal
.weak_definition _coal
_coal:
.long 3
.section __DATA,__data
.p2align 3
.globl _data
_data:
.quad _plain
.quad _undef+4
.quad _undef
.quad _weakref
.section __DATA,__mod_init_func,mod_init_funcs
.p2align 3
.quad _init
.section __DATA,__mod_term_func,mod_term_funcs
.p2align 3
.quad _init
.section __DATA,__nl_symbol_ptr,non_lazy_symbol_pointers
.p2align 3
.indirect_symbol _undef
.quad 0
.section __DATA,__interpose,interposing
.quad _plain
.quad _undef
.section "__DATA","__odd name",regular,live_support
.long 1
.section __LLVM,__empty
.section __DATA,__refs
.p2align 2
.long _data@GOT-.
.long _data@GOT-.+8
.long _undef@GOT-.
.section __DWARF,__debug_x,regular,debug
.long 7
.section __DATA,__objc_x,literal_pointers,no_dead_strip
.p2align 3
.quad _str2
.zerofill __DATA,__bss,_zero,24,3
.zerofill __DATA,__bss,_zero2,5,4
.globl _gz
.zerofill __DATA,__common,_gz,8,2
.comm _common,16,3
.comm _common1,1,0
.comm _bigal,64,12
.section __DATA,__thread_data,thread_local_regular
_tv$tlv$init:
.long 42
.tbss _tz$tlv$init, 8, 3
.section __DATA,__thread_vars,thread_local_variables
.globl _tv
.p2align 3
_tv:
.quad __tlv_bootstrap
.quad 0
.quad _tv$tlv$init
_tz:
.quad __tlv_bootstrap
.quad 0
.quad _tz$tlv$init
.globl _abs
.set _abs, 0x1234
.set _labs, 0x10
.desc _data, 0x10
.desc _undef, 0x10
.desc _abs, 0x10
.subsections_via_symbols
