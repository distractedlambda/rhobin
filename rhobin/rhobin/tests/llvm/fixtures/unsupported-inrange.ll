; A GEP constant with inrange. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

@t = global [4 x ptr] zeroinitializer
@p = global ptr getelementptr inbounds inrange(-8, 8) (i8, ptr @t, i64 8)
