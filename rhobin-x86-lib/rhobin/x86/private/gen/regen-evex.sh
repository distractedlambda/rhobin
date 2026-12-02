#!/bin/sh
# Regenerates the generated part of rhobin-x86-lib's EVEX tables
# (evex_tables.rhm, in this directory's parent) from what LLVM's disassembler decodes,
# printing it to stdout, to be pasted in place of the entries there (after
# "Generated entries"). Needs llvm-mc and llvm-objdump on PATH, of the LLVM
# release that the tests use. Takes a minute or so.
#
# genevex.py enumerates the encodings, llvmdis.py disassembles them (in both
# syntaxes) with llvm-objdump, genevex_tables.py turns that into entries in
# the tables' notation (see its comments for the forms it leaves out or
# adjusts by hand), and fmt.py wraps them.
set -e
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 "$here/genevex.py" "$tmp/evex.hex"
python3 "$here/llvmdis.py" "$tmp/evex.hex" "$tmp/evex.tsv"
python3 "$here/genevex_tables.py" "$tmp/evex.tsv" | python3 "$here/fmt.py"
