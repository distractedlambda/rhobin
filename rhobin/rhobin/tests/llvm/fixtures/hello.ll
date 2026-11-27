; A small module for the bitstream tests, with constants (including a wide
; integer), globals, a declaration, a definition with named values, metadata,
; and so a string table.
source_filename = "hello.c"
target datalayout = "e-m:e-i64:64-i128:128-n32:64-S128"
target triple = "aarch64-unknown-linux-gnu"

@greeting = private unnamed_addr constant [14 x i8] c"Hello, world!\00", align 1
@counter = global i32 0, align 4
@wide = global i128 170141183460469231731687303715884105727, align 16

declare i32 @puts(ptr noundef) nounwind

define i32 @main(i32 %argc, ptr %argv) nounwind {
entry:
  %call = call i32 @puts(ptr @greeting)
  %old = load i32, ptr @counter, align 4, !tbaa !1
  %new = add nsw i32 %old, 1
  store i32 %new, ptr @counter, align 4
  ret i32 0
}

!llvm.ident = !{!0}
!0 = !{!"rhobin test fixture"}
!1 = !{!"int", !2, i64 0}
!2 = distinct !{}
