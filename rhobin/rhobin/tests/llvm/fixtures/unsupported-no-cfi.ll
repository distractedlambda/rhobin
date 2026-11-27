; A no_cfi constant. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

declare void @g()

define ptr @f() {
  ret ptr no_cfi @g
}
