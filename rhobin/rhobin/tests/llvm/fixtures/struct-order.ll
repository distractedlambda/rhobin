; Unnamed structs that are each first used in a different kind of place, for
; checking that their numbers are those that llvm-dis gives them, which come
; from the order in which it finds them (not that of the bitcode's type
; table). Each struct's array says where it is used, in that order.
source_filename = "struct-order.ll"
target triple = "x86_64-unknown-linux-gnu"

%0 = type { [0 x i8] }
%1 = type { [1 x i8] }
%2 = type { [2 x i8] }
%3 = type { [3 x i8] }
%4 = type { [4 x i8] }
%5 = type { [5 x i8] }
%6 = type { [6 x i8] }
%7 = type { [7 x i8] }
%8 = type { [8 x i8] }
%9 = type { [9 x i8] }
%10 = type { [10 x i8] }
%11 = type { [11 x i8] }
%12 = type { [12 x i8] }
%13 = type { [13 x i8] }
%14 = type { [14 x i8] }
%15 = type { [15 x i8] }
%16 = type { [16 x i8] }
%17 = type { [17 x i8] }
%18 = type { [18 x i8] }
%19 = type { [19 x i8] }
%20 = type { [20 x i8] }

@g = global i32 0
; Within constants.
@cast = global i64 ptrtoint (ptr getelementptr (%0, ptr @g, i64 1) to i64)
@binary = global i64 sub (i64 ptrtoint (ptr getelementptr (%1, ptr @g, i64 1) to i64), i64 ptrtoint (ptr getelementptr (%2, ptr @g, i64 1) to i64))
@auth = global ptr ptrauth (ptr getelementptr (%3, ptr @g, i64 1), i32 2, i64 0, ptr getelementptr (%4, ptr @g, i64 1), ptr @g)
@array = global [1 x ptr] [ptr getelementptr (%5, ptr @g, i64 1)]
@alias = alias i32, getelementptr (%6, ptr @g, i64 1)

declare void @llvm.foo(metadata)
declare void @callee(ptr, ptr)

define void @f(ptr %p) !dbg !5 {
entry:
  ; As metadata operands.
  call void @llvm.foo(metadata ptr getelementptr (%7, ptr @g, i64 1))
  call void @llvm.foo(metadata !DIArgList(ptr getelementptr (%8, ptr @g, i64 1), ptr %p))
  ; In a node.
  call void @llvm.foo(metadata !11)
  ; In attributes.
  call void @callee(ptr sret(%10) %p, ptr byval(%11) %p)
  ; In a bundle and the arguments of a callbr.
  callbr void asm "", "r,!i"(ptr getelementptr (%12, ptr @g, i64 1)) [ "tag"(ptr getelementptr (%13, ptr @g, i64 1)) ]
      to label %next [label %next]

next:
  ; In attachments.
  fence seq_cst, !a !12, !b !13
  ; In debug records.
    #dbg_value(ptr getelementptr (%16, ptr @g, i64 1), !8, !DIExpression(), !10)
    #dbg_declare(ptr getelementptr (%17, ptr @g, i64 1), !8, !DIExpression(), !10)
    #dbg_value(!DIArgList(ptr getelementptr (%18, ptr @g, i64 1)), !8, !DIExpression(DW_OP_LLVM_arg, 0), !10)
    #dbg_assign(ptr getelementptr (%19, ptr @g, i64 1), !8, !DIExpression(), !14, ptr getelementptr (%20, ptr @g, i64 1), !DIExpression(), !10)
  ret void, !dbg !10
}

!llvm.dbg.cu = !{!0}
!llvm.module.flags = !{!2}

!0 = distinct !DICompileUnit(language: DW_LANG_C11, file: !1, emissionKind: FullDebug)
!1 = !DIFile(filename: "struct-order.c", directory: "/")
!2 = !{i32 2, !"Debug Info Version", i32 3}
!3 = !DISubroutineType(types: !4)
!4 = !{null}
!5 = distinct !DISubprogram(name: "f", scope: !1, file: !1, line: 1, type: !3, spFlags: DISPFlagDefinition, unit: !0, retainedNodes: !6)
!6 = !{!8}
!7 = !DIBasicType(name: "int", size: 32, encoding: DW_ATE_signed)
!8 = !DILocalVariable(name: "v", scope: !5, file: !1, line: 1, type: !9)
!9 = !DIDerivedType(tag: DW_TAG_pointer_type, baseType: !7, size: 64)
!10 = !DILocation(line: 1, column: 1, scope: !5)
!11 = !{ptr getelementptr (%9, ptr @g, i64 1)}
!12 = !{ptr getelementptr (%14, ptr @g, i64 1)}
!13 = !{ptr getelementptr (%15, ptr @g, i64 1)}
!14 = distinct !DIAssignID()
