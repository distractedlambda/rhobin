; Prologue data on a function. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

define void @f() prologue i32 7 {
  ret void
}
