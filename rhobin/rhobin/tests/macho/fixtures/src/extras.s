# Mach-O structures that compilers rarely emit on their own.
  .linker_option "-lz"
  .linker_option "-framework", "Foundation"
  .text
  .globl _f
_f:
  call L_stub
  movl L_local_ptr, %eax
  ret
  .data_region jt32
  .long 1, 2
  .end_data_region
  .p2align 2
_local_fn:
  ret

  .section __TEXT,__symbol_stub,symbol_stubs,pure_instructions,6
L_stub:
  .indirect_symbol _g
  hlt ; hlt ; hlt ; hlt ; hlt ; hlt

  .lazy_symbol_pointer
L_lazy:
  .indirect_symbol _g
  .long 0

  .non_lazy_symbol_pointer
L_local_ptr:
  .indirect_symbol _local_fn
  .long 0
  .indirect_symbol _abs
  .long 0

  .globl _alias
  _alias = _g
  _local_alias = _g
  _abs = 0x1234
  .globl _weak
  .weak_definition _weak
  .private_extern _weak
  .desc _weak, 0x20
  .data
_weak:
  .long 7
  .zerofill __DATA,__bigbss,_big,4096,4
