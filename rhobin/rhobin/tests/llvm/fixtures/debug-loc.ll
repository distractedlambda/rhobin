; Debug locations of instructions, including repeated ones (which LLVM
; writes as DEBUG_LOC_AGAIN, even across blocks and instructions without a
; location), and every field of a location. Their scopes are plain tuples
; rather than DISubprograms (so that decoding needs no debug info nodes),
; which LLVM's verifier rejects, so `build.sh` assembles this file without
; verifying it; and since the module has no "Debug Info Version" flag, LLVM's
; tools other than `llvm-bcanalyzer` drop the locations as they read it.
source_filename = "debug-loc.ll"
target triple = "aarch64-unknown-linux-gnu"

define i32 @f(i32 %x) {
entry:
  %a = add i32 %x, 1, !dbg !DILocation(line: 1, column: 2, scope: !0)
  %b = add i32 %a, 1, !dbg !DILocation(line: 1, column: 2, scope: !0)
  %c = add i32 %b, 1
  %d = add i32 %c, 1, !dbg !DILocation(line: 1, column: 2, scope: !0)
  %e = add i32 %d, 1, !dbg !DILocation(line: 3, scope: !1, isImplicitCode: true, atomGroup: 5, atomRank: 2)
  br label %next, !dbg !DILocation(line: 3, scope: !1, isImplicitCode: true, atomGroup: 5, atomRank: 2)

next:
  call void @g(), !dbg !DILocation(line: 3, scope: !1, isImplicitCode: true, atomGroup: 5, atomRank: 2)
  ret i32 %e, !dbg !DILocation(line: 4294967295, column: 65535, scope: !0, inlinedAt: !2)
}

declare void @g()

!0 = !{}
!1 = distinct !{}
!2 = !{!"not a DILocation"}
