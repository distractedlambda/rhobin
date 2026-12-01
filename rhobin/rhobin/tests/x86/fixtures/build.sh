#!/bin/sh
# Regenerates the object-file fixtures from the C sources in src/. The tests
# check properties that should hold for any reasonable compiler version (that
# every instruction decodes and survives a round trip through llvm-mc), not
# exact bytes, so regenerating with a different toolchain shouldn't break them.
set -e
cd "$(dirname "$0")"
CC="clang --target=x86_64-linux-gnu -fno-ident -fno-asynchronous-unwind-tables -c"
for opt in O0 O2; do
  $CC -$opt -msse4.2 src/sse.c -o sse-$opt.o
  $CC -$opt src/x87.c -o x87-$opt.o
  $CC -$opt src/general.c -o general-$opt.o
done
