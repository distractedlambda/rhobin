#!/bin/sh
# Regenerates the object-file fixtures from the C sources in src/. The tests
# check properties that should hold for any reasonable compiler version (that
# every instruction decodes and survives a round trip through llvm-mc), not
# exact bytes, so regenerating with a different toolchain shouldn't break them.
set -e
cd "$(dirname "$0")"
FLAGS="-fno-ident -fno-asynchronous-unwind-tables -c"
CC="clang --target=x86_64-linux-gnu $FLAGS"
CC32="clang --target=i386-linux-gnu $FLAGS"
for opt in O0 O2; do
  $CC -$opt -msse4.2 src/sse.c -o sse-$opt.o
  $CC -$opt src/x87.c -o x87-$opt.o
  $CC -$opt src/general.c -o general-$opt.o
  $CC32 -$opt src/x87.c -o x87-i386-$opt.o
  $CC32 -$opt src/general.c -o general-i386-$opt.o
done
VECTOR="-mavx2 -mfma -mf16c -mbmi -mbmi2 -maes -mgfni -mvaes -mvpclmulqdq"
$CC -O2 $VECTOR src/vector.c -o avx2-O2.o
$CC -O0 $VECTOR src/vector.c -o avx2-O0.o
$CC32 -O2 $VECTOR src/vector.c -o avx2-i386-O2.o
AVX512="-march=x86-64-v4 -mprefer-vector-width=512 -mavx512vnni -mavx512bf16 -mgfni -mvaes -mvpclmulqdq"
$CC -O2 $AVX512 src/vector.c -o avx512-O2.o
