#!/bin/sh
# Regenerates the bitcode fixtures from their sources: textual IR with
# llvm-as, and C and C++ with clang (for AArch64 Linux, without debug info
# except in debug.c). The tests check properties that should hold for any
# recent LLVM, not exact bytes, so regenerating with a different version
# shouldn't break them.
set -e
cd "$(dirname "$0")"
for f in *.ll; do
  llvm-as "$f" -o "${f%.ll}.bc"
done
target=--target=aarch64-unknown-linux-gnu
clang $target -O2 -emit-llvm -c program.c -o program.bc
clang++ $target -O1 -fexceptions -emit-llvm -c exceptions.cpp -o exceptions.bc
clang $target -O1 -g -fdebug-compilation-dir=. -emit-llvm -c debug.c -o debug.bc
