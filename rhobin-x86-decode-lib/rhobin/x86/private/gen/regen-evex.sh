#!/bin/sh
# Regenerates rhobin-x86-decode-lib's generated EVEX table entries
# (evex_generated.rhm, in this directory's parent) from what LLVM's
# disassembler decodes, printing the whole module to stdout; from that
# parent:
#
#   gen/regen-evex.sh > evex_generated.rhm
#
# Needs llvm-mc and llvm-objdump on PATH, of the LLVM release that the tests
# use. Takes a minute or so.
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
python3 "$here/genevex_tables.py" "$tmp/evex.tsv" | python3 "$here/fmt.py" > "$tmp/entries"

cat <<'EOF'
#lang rhombus/static

// The entries of `evex_tables.rhm`'s maps other than gathers and scatters,
// derived from what LLVM's disassembler decodes, over all values of the
// fields that select an instruction, and checked against it by the
// round-trip tests; so they define what LLVM's disassembler defines (less a
// few of its aliases, and the instructions that APX's EVEX promotes). See
// `evex_tables.rhm` for the maps and their notation. `gen/regen-evex.sh`
// regenerates this module.
//
// Derived from the LLVM Project, which is under the Apache License v2.0 with
// LLVM Exceptions; see `LICENSE-LLVM.txt`, at the root of this package, or
// https://llvm.org/LICENSE.txt.
// SPDX-License-Identifier: MIT AND Apache-2.0 WITH LLVM-exception

import:
  rhobin/x86/private/spec open

export:
  put_generated

// Puts each entry in the maps, as `put(map, pp, opcode, node)`.
fun put_generated(put :~ Function) :~ Void:
EOF
cat "$tmp/entries"
