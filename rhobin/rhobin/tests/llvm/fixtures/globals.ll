; Global variables, functions, and aliases with each linkage, visibility, DLL
; storage class, thread-local mode, and unnamed_addr kind; comdats, sections,
; GC names, alignments, address spaces, and module asm; unnamed globals and
; structs (named, unnamed, opaque, packed, and recursive); and attributes of
; every kind (enum, int, string, type, range, and range list).
source_filename = "globals.c"
target datalayout = "e-m:e-i8:8:32-i16:16:32-i64:64-i128:128-n32:64-S128-Fn32-P0-A0"
target triple = "aarch64-unknown-linux-gnu"

module asm "  .text"
module asm "  .globl asm_symbol"

%node = type { i32, ptr, %node.inner }
%node.inner = type <{ i8, i32 }>
%opaque = type opaque
%0 = type { i64, %1 }
%1 = type { float }
%list = type { ptr, %list.body }
%list.body = type { [2 x %list.body2] }
%list.body2 = type { i16 }

$any = comdat any
$exact = comdat exactmatch
$largest = comdat largest
$nodup = comdat nodeduplicate
$same = comdat samesize

@external = global i32 1
@internal = internal global i32 2
@private = private constant i32 3
@appending = appending global [1 x i32] [i32 4]
@linkonce = linkonce global i32 5, comdat($any)
@linkonce_odr = linkonce_odr global i32 6, comdat($exact)
@weak = weak global i32 7, comdat($largest)
@weak_odr = weak_odr global i32 8, comdat($nodup)
@common = common global i32 0, align 4
@extern_weak = extern_weak global i32
@available = available_externally global i32 9
@declared = external global %opaque
@hidden = hidden global i32 10
@protected = protected global i32 11
@dllimport = external dllimport global i32
@dllexport = dllexport global i32 12, comdat($same)
@tls = thread_local global i32 13
@tls.ld = thread_local(localdynamic) global i32 14
@tls.ie = thread_local(initialexec) global i32 15
@tls.le = thread_local(localexec) global i32 16
@ua = unnamed_addr constant i32 17
@lua = local_unnamed_addr constant i32 18
@ext_init = externally_initialized global i32 19
@aligned = global i64 20, align 32
@sectioned = global i32 21, section "mysection"
@sectioned2 = global i32 22, section "mysection", align 8
@addrspace = addrspace(3) global i32 23
@dso = dso_local global i32 24
@node = global %node zeroinitializer
@pair = global %0 zeroinitializer
@list = global %list zeroinitializer
@0 = private global i32 25
@1 = internal constant ptr @0
@gc.root = global ptr null, section "other"

@alias = alias i32, ptr @external
@alias.internal = internal alias i32, ptr @internal
@alias.hidden = hidden alias i32, ptr @hidden
@alias.tls = thread_local(localdynamic) alias i32, ptr @tls
@alias.ua = weak unnamed_addr alias i32, ptr @ua
@alias.gep = alias i8, getelementptr (i8, ptr @external, i64 1)
@alias.as = alias i32, ptr addrspace(3) @addrspace
@2 = alias i32, ptr @0
@alias.dllexport = dllexport alias i32, ptr @external

declare void @declared_fn()
declare extern_weak void @weak_fn()
declare dllimport void @imported()

define void @with_gc() section "text.gc" align 16 gc "shadow-stack" {
  ret void
}

define void @with_gc2() gc "statepoint-example" {
  ret void
}

define void @same_gc() comdat($any) gc "shadow-stack" {
  ret void
}

define internal fastcc void @internal_fn() unnamed_addr {
  ret void
}

define private void @private_fn() local_unnamed_addr {
  ret void
}

define hidden coldcc void @hidden_fn() {
  ret void
}

define protected cc 77 void @protected_fn() {
  ret void
}

define dllexport void @exported() {
  ret void
}

define linkonce_odr void @linkonce_fn() comdat($exact) {
  ret void
}

define weak void @weak_def() {
  ret void
}

define void @unnamed_user() {
  call void @3()
  ret void
}

define internal void @3() {
  ret void
}

define dso_local void @dso_fn() addrspace(1) {
  ret void
}

; Attributes of every kind, on functions, return values, and parameters.
define noundef range(i32 0, 10) i32 @attrs(
    ptr noalias nocapture noundef nonnull readonly align 8 dereferenceable(16) %a,
    ptr byval(%node) align 4 %b,
    ptr %c,
    ptr byref(i32) %d,
    ptr %e,
    ptr %f,
    i32 signext range(i32 -5, 5) %g,
    i128 range(i128 -170141183460469231731687303715884105728, 170141183460469231731687303715884105727) %h,
    ptr initializes((0, 4), (8, 12)) %i,
    ptr initializes((0, 8)) dead_on_unwind writable %j,
    float nofpclass(nan inf) %k,
    ptr captures(address) %l,
    ptr dereferenceable_or_null(8) preallocated(i32) %m)
    #0 {
  ret i32 0
}

define void @inalloca_fn(ptr inalloca(i32) %p) {
  ret void
}

define void @sret_fn(ptr sret(%0) %p) {
  ret void
}

declare ptr @alloc(i64, i64) #1
declare void @takes_ptr(ptr)

define void @call_attrs(ptr %p) {
  %r = call noalias ptr @alloc(i64 noundef 8, i64 1) #2
  call void @with_gc() "call-string"="x"
  call void asm "", "=*m"(ptr elementtype(i32) %p)
  ret void
}

attributes #0 = { nounwind ssp uwtable(sync) memory(argmem: readwrite) "frame-pointer"="non-leaf" "no-trapping-math" vscale_range(1,16) alignstack=16 allockind("alloc,zeroed") }
attributes #1 = { allocsize(0,1) "alloc-family"="malloc" mustprogress }
attributes #2 = { builtin nounwind memory(none) }
