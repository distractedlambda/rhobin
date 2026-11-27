; A ptrauth constant. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

@g = global i32 0
@p = global ptr ptrauth (ptr @g, i32 0)
