; A blockaddress constant. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

define ptr @f() {
entry:
  br label %target
target:
  ret ptr blockaddress(@f, %target)
}
