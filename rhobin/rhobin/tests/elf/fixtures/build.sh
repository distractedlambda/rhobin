#!/bin/sh
# Regenerates the object-file fixtures. The tests check properties that should
# hold for any reasonable compiler version, not exact bytes, so regenerating
# with a different toolchain shouldn't break them.
set -e
cd "$(dirname "$0")"
CFLAGS="-O1 -fcommon -fno-ident"
clang --target=x86_64-linux-gnu $CFLAGS -c src/hello.c -o hello-x86_64.o
clang --target=aarch64-linux-gnu $CFLAGS -c src/hello.c -o hello-aarch64.o
clang --target=i386-linux-gnu $CFLAGS -c src/hello.c -o hello-i386.o
clang --target=powerpc64-linux-gnu $CFLAGS -c src/hello.c -o hello-ppc64.o
clang --target=mips-linux-gnu $CFLAGS -c src/hello.c -o hello-mips.o
clang++ --target=x86_64-linux-gnu -O1 -fno-ident -c src/inline.cc -o inline-x86_64.o
# GNU as lays out objects differently from LLVM (e.g., a separate .shstrtab).
if command -v aarch64-linux-gnu-gcc > /dev/null; then
  aarch64-linux-gnu-gcc $CFLAGS -c src/hello.c -o hello-aarch64-gcc.o
elif [ "$(uname -sm)" = "Linux aarch64" ]; then
  gcc $CFLAGS -c src/hello.c -o hello-aarch64-gcc.o
else
  echo "skipping hello-aarch64-gcc.o: no GCC targeting aarch64-linux" >&2
fi
