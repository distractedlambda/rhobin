; Function-local metadata: parameters and instructions (including later ones)
; as metadata, DIArgLists (including a repeated one, and ones with
; constants), function-local metadata in operand bundles, and metadata as a
; variadic argument, which LLVM can only read back when the metadata's ID is
; at least the call's value ID (as for the node here, since the module has
; more metadata than values).
source_filename = "local-metadata.ll"
target triple = "aarch64-unknown-linux-gnu"

declare void @llvm.foo(metadata)
declare void @llvm.bar(metadata, metadata)
declare void @llvm.va(...)
declare void @g()

define i32 @f(i32 %x, ptr %p) {
entry:
  call void @llvm.foo(metadata i32 %x)
  call void @llvm.foo(metadata ptr %p)
  call void @llvm.foo(metadata i32 %later)
  call void @llvm.bar(metadata !DIArgList(i32 %x, i32 1), metadata !DIArgList(i32 %x, i32 1))
  call void @llvm.foo(metadata !DIArgList(i32 %later, ptr null))
  call void @llvm.foo(metadata !DIArgList())
  call void @g() [ "tag"(metadata i32 %x, metadata !DIArgList(ptr %p)) ]
  br label %next

next:
  %later = add i32 %x, 1
  call void @llvm.foo(metadata i32 %later)
  call void @llvm.foo(metadata i32 7)
  call void (...) @llvm.va(i32 %later, metadata !9)
  ret i32 %later
}

!named = !{!0, !1, !2, !3, !4, !5, !6, !7, !8, !9}

!0 = !{!"zero"}
!1 = !{!"one"}
!2 = !{!"two"}
!3 = !{!"three"}
!4 = !{!"four"}
!5 = !{!"five"}
!6 = !{!"six"}
!7 = !{!"seven"}
!8 = !{!"eight"}
!9 = !{!"nine"}
