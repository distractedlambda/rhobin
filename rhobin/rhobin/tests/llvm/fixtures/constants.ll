; Every supported kind of constant: integers (narrow, negative, and wide),
; floating-point numbers of every type, null, zeroinitializer, none, undef,
; poison, aggregates, data arrays and vectors, strings (with and without a
; terminating NUL), global references, and the constant expressions cast,
; binop, fneg, and gep, including forward references between constants.
source_filename = "constants.ll"
target datalayout = "e-m:e-i8:8:32-i16:16:32-i64:64-i128:128-n32:64-S128-Fn32"
target triple = "aarch64-unknown-linux-gnu"

%struct = type { i8, i32, ptr }

@i1 = global i1 true
@i8 = global i8 -1
@i16 = global i16 1234
@i32.zero = global i32 0
@i32.neg = global i32 -2147483648
@i64 = global i64 -9223372036854775808
@i64.max = global i64 9223372036854775807
@i128 = global i128 -170141183460469231731687303715884105728
@i128.big = global i128 18446744073709551616
@i200 = global i200 -1
@i33 = global i33 4294967296
@half = global half 0xH3C00
@bfloat = global bfloat 0xR3F80
@float = global float 1.5
@float.zero = global float 0.0
@float.negzero = global float -0.0
@double = global double -2.25
@x86_fp80 = global x86_fp80 0xK4000C000000000000000
@fp128 = global fp128 0xL00000000000000004000800000000000
@ppc_fp128 = global ppc_fp128 0xM3FF00000000000000000000000000000
@ptr.null = global ptr null
@ptr.as = global ptr addrspace(2) null
@zero.struct = global %struct zeroinitializer
@zero.array = global [4 x i32] zeroinitializer
@zero.vector = global <4 x float> zeroinitializer
@undef = global i32 undef
@poison = global i32 poison
@struct = global %struct { i8 1, i32 2, ptr @i32.zero }
@literal = global { i32, float } { i32 3, float 4.0 }
@packed = global <{ i8, i16 }> <{ i8 5, i16 6 }>
@array.ptrs = global [2 x ptr] [ptr @i8, ptr @struct]
@array.nested = global [2 x [2 x i32]] [[2 x i32] [i32 1, i32 2], [2 x i32] [i32 3, i32 4]]
@array.mixed = global [2 x %struct] [%struct { i8 7, i32 undef, ptr null }, %struct zeroinitializer]
@data.i8 = global [3 x i8] c"\01\02\03"
@data.i16 = global [3 x i16] [i16 1, i16 -2, i16 3]
@data.i32 = global [2 x i32] [i32 10, i32 20]
@data.i64 = global [2 x i64] [i64 -1, i64 2]
@data.float = global [2 x float] [float 1.0, float 2.0]
@data.double = global [2 x double] [double 1.0, double -0.0]
@data.half = global [2 x half] [half 0xH3C00, half 0xH4000]
@data.vector = global <4 x i32> <i32 1, i32 2, i32 3, i32 4>
@splat = global <4 x i32> splat (i32 7)
@vector.ptrs = global <2 x ptr> <ptr @i8, ptr null>
@string = global [6 x i8] c"hello\00"
@string.nonul = global [5 x i8] c"hello"
@string.inner = global [4 x i8] c"a\00b\00"
@string.empty = global [0 x i8] zeroinitializer
@empty.struct = global {} zeroinitializer
@cast.ptrtoint = global i64 ptrtoint (ptr @i32.zero to i64)
@cast.addrspace = global ptr addrspace(2) addrspacecast (ptr @i32.zero to ptr addrspace(2))
@binop = global i64 add (i64 ptrtoint (ptr @i8 to i64), i64 1)
@binop.nsw = global i64 sub nuw nsw (i64 ptrtoint (ptr @i8 to i64), i64 ptrtoint (ptr @i16 to i64))
@binop.xor = global i64 xor (i64 ptrtoint (ptr @i8 to i64), i64 -1)
@gep = global ptr getelementptr (i8, ptr @data.i8, i64 1)
@gep.inbounds = global ptr getelementptr inbounds (%struct, ptr @struct, i64 0, i32 2)
@gep.flags = global ptr getelementptr nusw nuw ([4 x i32], ptr @zero.array, i64 0, i64 3)
@gep.vector = global <2 x ptr> getelementptr (i8, <2 x ptr> <ptr @i8, ptr @i16>, <2 x i64> <i64 1, i64 2>)
@forward = global ptr @later
@later = global [2 x ptr] [ptr @forward, ptr getelementptr (i8, ptr @forward, i64 8)]
@self = global ptr @self

define float @local_constants(i32 %x, float %f) {
  %a = add i32 %x, 100000
  %b = fadd float %f, 0x3FB99999A0000000
  %c = fneg float %f
  %d = icmp eq ptr getelementptr (i8, ptr @i8, i64 2), null
  %e = select i1 %d, <2 x i32> <i32 1, i32 2>, <2 x i32> zeroinitializer
  %g = add i64 ptrtoint (ptr @i16 to i64), 1
  %h = insertvalue { i32, float } undef, i32 7, 0
  %i = load i8, ptr getelementptr inbounds (%struct, ptr @struct, i64 0, i32 0)
  %g.wide = zext i64 %g to i128
  %j = add i128 %g.wide, 340282366920938463463374607431768211455
  %k = fadd x86_fp80 0xK3FFF8000000000000000, 0xK3FFF8000000000000000
  %l = extractelement <4 x float> <float 1.0, float poison, float undef, float 2.0>, i32 1
  ret float %b
}
