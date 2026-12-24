#!/bin/sh
# Regenerates the object-file fixtures. The tests check how the objects
# behave once linked, not their bytes, so regenerating them with a different
# toolchain shouldn't break the tests.
set -e
cd "$(dirname "$0")"
CFLAGS="-O1 -fcommon -fno-ident"
for src in basic other mutual_a mutual_b; do
  clang --target=aarch64-linux-gnu $CFLAGS -fPIC -c src/$src.c -o $src-elf-aarch64.o
  clang --target=x86_64-linux-gnu $CFLAGS -fPIC -c src/$src.c -o $src-elf-x86_64.o
  clang --target=arm64-apple-macos11 $CFLAGS -c src/$src.c -o $src-macho-arm64.o
  clang --target=x86_64-apple-macos10.15 $CFLAGS -c src/$src.c -o $src-macho-x86_64.o
done
# The large code model, which uses absolute addresses in code (MOVW
# relocations on AArch64, and 64-bit immediates on x86-64).
clang --target=aarch64-linux-gnu $CFLAGS -fno-pic -mcmodel=large -c src/basic.c -o large-elf-aarch64.o
clang --target=x86_64-linux-gnu $CFLAGS -fno-pic -mcmodel=large -c src/basic.c -o large-elf-x86_64.o
# The small code model without PIC, which assumes that the object is loaded
# in the low 2 GiB of memory.
clang --target=x86_64-linux-gnu $CFLAGS -fno-pic -c src/basic.c -o nopic-elf-x86_64.o
# The same for a batch, whose references to each other's code and data are
# PC-relative even without PIC, so the batch links anywhere.
for src in mutual_a mutual_b; do
  clang --target=aarch64-linux-gnu $CFLAGS -fno-pic -c src/$src.c -o nopic_$src-elf-aarch64.o
  clang --target=x86_64-linux-gnu $CFLAGS -fno-pic -c src/$src.c -o nopic_$src-elf-x86_64.o
done
clang --target=aarch64-linux-gnu -c src/branches-aarch64.s -o branches-elf-aarch64.o
clang --target=x86_64-linux-gnu $CFLAGS -fPIC -c src/tls.c -o tls-elf-x86_64.o
clang --target=arm64-apple-macos11 $CFLAGS -c src/tls.c -o tls-macho-arm64.o
for arch in arm64 x86_64; do
  clang --target=$arch-apple-macos11 -c src/relocs-macho-$arch.s -o relocs-macho-$arch.o
done
