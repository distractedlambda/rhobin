; The x86_amx type. The decoder reports it as unsupported.
target triple = "x86_64-unknown-linux-gnu"

define void @f(ptr %p) {
  %t = load x86_amx, ptr %p
  ret void
}
