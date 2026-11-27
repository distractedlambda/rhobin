#!/bin/sh
# Regenerates the bitcode fixtures from their sources: textual IR with
# llvm-as, and C and C++ with clang (for AArch64 Linux, without debug info
# except in debug.c; and funclets.cpp for x86-64 Windows, whose funclet-based
# exception handling it tests, with opt removing the compile unit that clang
# adds there even without debug info). The tests check properties that should
# hold for any recent LLVM, not exact bytes, so regenerating with a different
# version shouldn't break them. The debug locations of debug-loc.ll have
# scopes that the verifier rejects, so it is assembled without verifying it.
set -e
cd "$(dirname "$0")"
for f in *.ll; do
  case "$f" in
    debug-loc.ll) llvm-as -disable-verify "$f" -o "${f%.ll}.bc" ;;
    *) llvm-as "$f" -o "${f%.ll}.bc" ;;
  esac
done
target=--target=aarch64-unknown-linux-gnu
clang $target -O2 -emit-llvm -c program.c -o program.bc
clang++ $target -O1 -fexceptions -emit-llvm -c exceptions.cpp -o exceptions.bc
clang $target -O1 -g -fdebug-compilation-dir=. -emit-llvm -c debug.c -o debug.bc
# With compiler-rt, which provides the CPU features that function
# multiversioning needs (it's otherwise disabled on AArch64).
clang $target --rtlib=compiler-rt -O1 -emit-llvm -c ifunc.c -o ifunc.bc
clang $target -O1 -fsanitize=address -emit-llvm -c sanitizer.c -o sanitizer.bc
clang $target -O1 -emit-llvm -c labels.c -o labels.bc
clang++ $target -O2 -emit-llvm -c vtables.cpp -o vtables.bc
clang++ --target=x86_64-pc-windows-msvc -O1 -fexceptions -emit-llvm -c funclets.cpp -o - \
  | opt -strip-debug -o funclets.bc
