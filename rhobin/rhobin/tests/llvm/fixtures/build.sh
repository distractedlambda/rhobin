#!/bin/sh
# Regenerates the bitcode fixtures from their textual IR. The tests check
# properties that should hold for any recent LLVM, not exact bytes, so
# regenerating with a different version shouldn't break them.
set -e
cd "$(dirname "$0")"
for f in *.ll; do
  llvm-as "$f" -o "${f%.ll}.bc"
done
