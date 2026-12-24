; The vector operations that are constant expressions, in the forms that LLVM
; doesn't fold: splats of scalable type (as LLVM writes them, for an integer
; and for a global's address), other shufflevectors of scalable type (which
; change the length, or choose nothing), an insertion of another element than
; the first, and insertions and extractions at an index or from a vector that
; isn't known.
target datalayout = "e-m:e-i64:64-i128:128-n32:64-S128"
target triple = "aarch64-unknown-linux-gnu"

@g = global i32 0
@at_address = global i64 extractelement (<2 x i64> <i64 1, i64 2>, i64 ptrtoint (ptr @g to i64))

define <vscale x 4 x i32> @splat_int(<vscale x 4 x i32> %x) {
  %y = add <vscale x 4 x i32> %x, splat (i32 7)
  ret <vscale x 4 x i32> %y
}

define <vscale x 2 x ptr> @splat_ptr() {
  ret <vscale x 2 x ptr> shufflevector (<vscale x 2 x ptr> insertelement (<vscale x 2 x ptr> poison, ptr @g, i64 0), <vscale x 2 x ptr> poison, <vscale x 2 x i32> zeroinitializer)
}

define <vscale x 8 x i16> @widen() {
  ret <vscale x 8 x i16> shufflevector (<vscale x 2 x i16> insertelement (<vscale x 2 x i16> poison, i16 -3, i32 0), <vscale x 2 x i16> poison, <vscale x 8 x i32> zeroinitializer)
}

define <vscale x 2 x i64> @insert_second() {
  ret <vscale x 2 x i64> insertelement (<vscale x 2 x i64> splat (i64 1), i64 5, i64 1)
}

define <2 x i64> @insert_at_address() {
  ret <2 x i64> insertelement (<2 x i64> <i64 1, i64 2>, i64 9, i64 ptrtoint (ptr @g to i64))
}

define i32 @extract_of_cast() {
  ret i32 extractelement (<vscale x 4 x i32> bitcast (<vscale x 2 x i64> splat (i64 5) to <vscale x 4 x i32>), i32 1)
}
