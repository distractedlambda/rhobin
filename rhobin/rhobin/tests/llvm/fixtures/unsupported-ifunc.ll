; An ifunc. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

define ptr @resolver() {
  ret ptr null
}

@f = ifunc void (), ptr @resolver
