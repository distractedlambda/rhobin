; Prefix data on a function. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

define void @f() prefix i32 123 {
  ret void
}
