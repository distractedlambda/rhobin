#!/bin/sh
# Regenerates the disasm fixture objects: prog.c and prog.cc compiled by
# clang for ELF x86-64, AArch64, and i386 and for Mach-O x86-64, arm64, and
# i386 (for macOS 10.7, the first with thread-local variables),
# at -O2 (ELF: position-independent) and -O0 (ELF: not
# position-independent); vector.c compiled at -O2 with AVX2 and AVX-512
# for x86 and with SVE2 for AArch64; and the .s files assembled by llvm-mc
# for the targets in their names (the locals-*.s keeping relocations against
# local symbols, as GNU's assembler does). The tests check properties that
# survive regeneration, not exact bytes.
set -e
cd "$(dirname "$0")"
for target in x86_64-linux-gnu aarch64-linux-gnu i386-linux-gnu x86_64-apple-macos11 \
    arm64-apple-macos11 i386-apple-macos10.7; do
  case $target in
  *linux*) o2=-fPIC; o0=-fno-pic ;;
  *) o2=; o0= ;;
  esac
  CC="clang --target=$target -ffreestanding -c"
  $CC -O2 $o2 prog.c -o "c-O2-$target.o"
  $CC -O0 $o0 prog.c -o "c-O0-$target.o"
  $CC -O2 $o2 -std=c++17 prog.cc -o "cc-O2-$target.o"
  $CC -O0 $o0 -std=c++17 prog.cc -o "cc-O0-$target.o"
done
for source in relocs-*.s types-*.s sections-*.s flags-*.s attrs-*.s atoms-*.s stubs-*.s; do
  name=${source%.s}
  llvm-mc -triple="${name#*-}" -filetype=obj "$source" -o "$name.o"
done
V="clang -ffreestanding -c -O2 vector.c"
$V --target=x86_64-linux-gnu -fPIC -march=x86-64-v3 -o vec-avx2-x86_64-linux-gnu.o
$V --target=x86_64-linux-gnu -fPIC -march=x86-64-v4 -mprefer-vector-width=512 \
  -o vec-avx512-x86_64-linux-gnu.o
$V --target=i386-linux-gnu -fPIC -march=x86-64-v4 -mprefer-vector-width=512 \
  -o vec-avx512-i386-linux-gnu.o
$V --target=x86_64-apple-macos11 -march=x86-64-v4 -mprefer-vector-width=512 \
  -o vec-avx512-x86_64-apple-macos11.o
$V --target=aarch64-linux-gnu -fPIC -march=armv9-a+sve2 -o vec-sve2-aarch64-linux-gnu.o
$V --target=arm64-apple-macos11 -o vec-arm64-apple-macos11.o
for target in x86_64-linux-gnu i386-linux-gnu aarch64-linux-gnu; do
  llvm-mc -triple=$target -filetype=obj -reloc-section-sym=internal "locals-$target.s" \
    -o "locals-$target.o"
done
