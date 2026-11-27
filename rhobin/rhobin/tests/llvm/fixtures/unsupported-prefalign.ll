; A preferred alignment on a function. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

define void @f() prefalign(32) {
  ret void
}
