#!/bin/sh
# Regenerates the disasm fixture objects: prog.c and prog.cc compiled by
# clang for ELF x86-64, AArch64, and i386 and for Mach-O x86-64 and arm64,
# at -O2 (ELF: position-independent) and -O0 (ELF: not
# position-independent), and the relocs-*.s assembled by llvm-mc. The tests check properties that
# survive regeneration, not exact bytes.
set -e
cd "$(dirname "$0")"
for target in x86_64-linux-gnu aarch64-linux-gnu i386-linux-gnu x86_64-apple-macos11 arm64-apple-macos11; do
  case $target in
  *linux*) o2=-fPIC; o0=-fno-pic ;;
  *) o2=; o0= ;;
  esac
  CC="clang --target=$target -ffreestanding -c"
  $CC -O2 $o2 prog.c -o "c-O2-$target.o"
  $CC -O0 $o0 prog.c -o "c-O0-$target.o"
  $CC -O2 $o2 -std=c++17 prog.cc -o "cc-O2-$target.o"
  $CC -O0 $o0 -std=c++17 prog.cc -o "cc-O0-$target.o"
  llvm-mc -triple=$target -filetype=obj "relocs-$target.s" -o "relocs-$target.o"
done
