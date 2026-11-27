; The byte types and their constants (narrow and wide, scalar and vector,
; strings and data), x86_amx (in a struct and as intrinsics' operands), and
; target extension types (with type and integer parameters, as vector
; elements, and with zeroinitializer, undef, and poison).
target triple = "x86_64-unknown-linux-gnu"

%withamx = type { x86_amx, i32 }

@b8 = global b8 -1
@b1 = global b1 1
@b128 = global b128 -2
@bzero = global b32 0
@cstring = global [4 x b8] c"abc\00"
@string = global [3 x b8] c"a\00b"
@data = global [2 x b16] [b16 1, b16 -1]
@splat = global <4 x b32> splat (b32 7)
@bvec = global <2 x b64> <b64 1, b64 -1>
@wide_vec = global <2 x b128> <b128 1, b128 -1>
@byte_zeros = global { b8, <2 x b8>, [2 x b8] } zeroinitializer
@image = external global target("spirv.Image", void, 1, 2)
@event = global target("spirv.Event") zeroinitializer
@tvec = global <2 x target("llvm.test.vectorelement")> zeroinitializer

define void @amx(ptr %p) {
  %t = call x86_amx @llvm.x86.tileloadd64.internal(i16 8, i16 8, ptr %p, i64 64)
  call void @llvm.x86.tilestored64.internal(i16 8, i16 8, ptr %p, i64 64, x86_amx %t)
  ret void
}

define b32 @bytes(b32 %x, ptr %p) {
  %v = load b32, ptr %p
  %c = bitcast b32 %v to <4 x b8>
  store <4 x b8> %c, ptr %p
  %s = select i1 true, b32 %x, b32 5
  ret b32 %s
}

define target("custom") @target(target("custom", i32, %withamx, 0, 4294967295) %x, i1 %c) {
  %s = select i1 %c, target("custom") undef, target("custom") poison
  ret target("custom") %s
}

declare x86_amx @llvm.x86.tileloadd64.internal(i16, i16, ptr, i64)
declare void @llvm.x86.tilestored64.internal(i16, i16, ptr, i64, x86_amx)
declare void @scalable(target("riscv.vector.tuple", <vscale x 8 x i8>, 2), target("aarch64.svcount"))
