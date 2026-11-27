; A dso_local_equivalent constant. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

declare void @g()

@p = global ptr dso_local_equivalent @g
