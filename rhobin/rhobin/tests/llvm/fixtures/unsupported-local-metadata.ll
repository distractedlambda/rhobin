; A local value as metadata. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

declare void @llvm.foo(metadata)

define void @f(i32 %x) {
  call void @llvm.foo(metadata i32 %x)
  ret void
}
