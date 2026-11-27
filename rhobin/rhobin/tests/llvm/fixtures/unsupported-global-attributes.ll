; Attributes on a global variable. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

@g = global i32 0 #0

attributes #0 = { "bss-section"="foo" }
