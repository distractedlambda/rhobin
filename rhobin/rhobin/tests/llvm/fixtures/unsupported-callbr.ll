; A callbr instruction. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

define void @f() {
  callbr void asm "", "!i"() to label %a [label %b]
a:
  ret void
b:
  ret void
}
