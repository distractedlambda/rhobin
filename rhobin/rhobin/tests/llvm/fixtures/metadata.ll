; Metadata in every supported form: strings, uniqued and distinct tuples
; (including empty ones, cycles, and forward references), constants as
; metadata, named metadata, attachments to instructions, global variables,
; function declarations, and function definitions, metadata as call
; arguments (strings, nodes, and constants), and nodes used by only one
; function, which LLVM writes in that function's own metadata block.
source_filename = "metadata.ll"
target datalayout = "e-m:e-i8:8:32-i16:16:32-i64:64-i128:128-n32:64-S128-Fn32"
target triple = "aarch64-unknown-linux-gnu"

@counter = global i32 0, !annotation !10, !custom !11
@other = global i32 0, align 4, !custom !11

declare void @llvm.foo(metadata)
declare !custom !12 void @external()
declare void @llvm.bar(metadata, metadata)
declare void @use(i32)

define i32 @attached(ptr %p, i32 %n) !custom !13 !annotation !10 {
entry:
  %v = load i32, ptr %p, align 4, !tbaa !1, !range !5, !noundef !6
  br label %loop

loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %next = add i32 %i, 1, !custom !14
  %done = icmp eq i32 %next, %n
  br i1 %done, label %exit, label %loop, !llvm.loop !7, !prof !15

exit:
  call void @llvm.foo(metadata !"a string")
  call void @llvm.foo(metadata !20)
  call void @llvm.foo(metadata i32 42)
  call void @llvm.bar(metadata !21, metadata ptr @counter)
  call void @use(i32 %v), !local !22
  ret i32 %v
}

define void @second() {
  call void @use(i32 0), !local !23
  ret void
}

!llvm.ident = !{!0}
!named.empty = !{}
!named.many = !{!0, !6, !16, !16}
!llvm.module.flags = !{!17, !18}

!0 = !{!"metadata fixture"}
!1 = !{!2, !2, i64 0}
!2 = !{!"int", !3, i64 0}
!3 = !{!"omnipotent char", !4, i64 0}
!4 = !{!"Simple C/C++ TBAA"}
!5 = !{i32 0, i32 100}
!6 = !{}
!7 = distinct !{!7, !8, !9}
!8 = !{!"llvm.loop.mustprogress"}
!9 = !{!"llvm.loop.unroll.disable"}
!10 = !{!"annotation text"}
!11 = distinct !{}
!12 = !{!"declaration", null, !11}
!13 = !{!"definition", i64 -1, float 1.5, ptr @counter, ptr null}
!14 = !{!14}
!15 = !{!"branch_weights", i32 1, i32 2000}
!16 = distinct !{!"distinct named", !24}
!17 = !{i32 1, !"wchar_size", i32 4}
!18 = !{i32 7, !"frame-pointer", i32 1}
!20 = !{!"call argument node"}
!21 = !{!"function-local node", !22}
!22 = !{!"only used in @attached", !25}
!23 = distinct !{!"only used in @second"}
!24 = !{!"forward reference target"}
!25 = !{!"another local string"}
