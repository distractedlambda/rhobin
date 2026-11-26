#!/bin/sh
# Regenerates the object-file fixtures. The tests check properties that should
# hold for any reasonable compiler version, not exact bytes, so regenerating
# with a different toolchain shouldn't break them. No Apple SDK is needed.
set -e
cd "$(dirname "$0")"
CFLAGS="-O1 -fcommon"
# macOS 13 gets LC_BUILD_VERSION; older OS versions get LC_VERSION_MIN_*.
clang --target=arm64-apple-macos13 $CFLAGS -c src/hello.c -o hello-arm64.o
clang --target=x86_64-apple-macos10.12 $CFLAGS -c src/hello.c -o hello-x86_64.o
# 32-bit targets, whose objects have scattered relocations and indirect symbols.
clang --target=i386-apple-macos10.7 $CFLAGS -c src/hello.c -o hello-i386.o
clang --target=armv7-apple-ios9 $CFLAGS -c src/hello.c -o hello-armv7.o
clang --target=arm64_32-apple-watchos8 $CFLAGS -c src/hello.c -o hello-arm64_32.o
clang --target=i386-apple-macos10.7 -c src/extras.s -o extras-i386.o
