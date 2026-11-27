; Constants and instructions that compiled C and C++ rarely produce:
; dso_local_equivalent, no_cfi, ptrauth (in its short and full forms),
; GEPs with inrange, blockaddress constants that refer to the blocks of a
; later function (from an initializer and from another function's body),
; funclet pads with arguments, a catchswitch that unwinds to a block, and a
; callbr without a result.
target datalayout = "e-m:e-i64:64-i128:128-n32:64-S128"
target triple = "aarch64-unknown-linux-gnu"

@g = global i32 0
@disc = global i8 0
@ds = external global i8
@vt = constant { [4 x ptr], [2 x ptr] } zeroinitializer
@vptr = global ptr getelementptr inbounds inrange(-8, 24) ({ [4 x ptr], [2 x ptr] }, ptr @vt, i64 0, i32 0, i64 1)
@vptr2 = global ptr getelementptr inrange(0, 16) ({ [4 x ptr], [2 x ptr] }, ptr @vt, i64 0, i32 1, i64 0)
@equiv = global ptr dso_local_equivalent @callee
@nocfi = global ptr no_cfi @callee
@auth = global ptr ptrauth (ptr @g, i32 2)
@auth_full = global ptr ptrauth (ptr @g, i32 1, i64 1234, ptr @disc, ptr @ds)
@targets = global [2 x ptr] [ptr blockaddress(@later, %one), ptr blockaddress(@later, %two)]

declare void @callee()
declare i32 @__CxxFrameHandler3(...)

define ptr @earlier() {
  ret ptr blockaddress(@later, %two)
}

define void @later(ptr %p) {
entry:
  indirectbr ptr %p, [label %one, label %two]
one:
  ret void
two:
  ret void
}

define void @funclets() personality ptr @__CxxFrameHandler3 {
entry:
  invoke void @callee() to label %done unwind label %dispatch
dispatch:
  %cs = catchswitch within none [label %handler] unwind label %cleanup
handler:
  %cp = catchpad within %cs [ptr null, i32 64, ptr null]
  catchret from %cp to label %done
cleanup:
  %cl = cleanuppad within none [i32 7, ptr @g]
  cleanupret from %cl unwind to caller
done:
  ret void
}

define void @asm_goto() {
entry:
  callbr void asm sideeffect "b ${0:l}", "!i"() to label %fallthrough [label %taken]
fallthrough:
  ret void
taken:
  ret void
}
