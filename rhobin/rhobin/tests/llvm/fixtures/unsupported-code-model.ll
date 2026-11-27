; A code model on a global. The decoder reports it as unsupported.
target triple = "aarch64-unknown-linux-gnu"

@g = global i32 0, code_model "small"
