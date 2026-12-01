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
$CC vector.c -o vector.o
$CC -march=armv8.2-a+dotprod+fp16 vector.c -o vector-v8.2.o
$CC -march=armv9-a+sve2 vector.c -o vector-sve2.o
$CC -march=armv8-a+crypto neon.c -o neon.o
$CC -march=armv8.6-a+fp16+fp16fml+sha3+sm4+crypto neon-v8.6.c -o neon-v8.6.o
$CC -march=armv9-a+sve2+sve2-aes+sve2-sha3+sve2-bitperm sve.c -o sve.o
$CC -march=armv9.2-a+sme2+sme-i16i64+sme-f64f64 sme.c -o sme.o
