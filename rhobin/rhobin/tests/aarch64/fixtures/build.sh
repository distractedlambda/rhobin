#!/bin/sh
# Regenerates the aarch64 fixture objects with clang. The tests check
# properties that survive regeneration (every instruction round-trips), not
# exact bytes.
set -e
cd "$(dirname "$0")"
CC="clang --target=aarch64-linux-gnu -ffreestanding -fPIC -O2 -c"
$CC general.c -o general.o
$CC -march=armv8-a atomics.c -o atomics-v8.0.o
$CC -march=armv8.1-a atomics.c -o atomics-v8.1.o
$CC -march=armv8.5-a+memtag+rcpc -mbranch-protection=standard general.c -o general-v8.5.o
$CC -march=armv8.5-a+rcpc -mbranch-protection=standard atomics.c -o atomics-v8.5.o
