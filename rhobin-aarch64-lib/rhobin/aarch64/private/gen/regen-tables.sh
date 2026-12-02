#!/bin/sh
# Regenerates one of rhobin-aarch64-lib's encoding tables,
# sve_table.rhm or sme_table.rhm (in this directory's parent), from LLVM's
# TableGen records, printing the whole module to stdout; from that parent:
#
#   gen/regen-tables.sh <llvm-project> sve > sve_table.rhm
#   gen/regen-tables.sh <llvm-project> sme > sme_table.rhm
#
# <llvm-project> is a checkout of LLVM's sources (only `llvm/include` and
# `llvm/lib/Target/AArch64` are read) at the release that the tests use, and
# `llvm-tblgen` of that release must be on PATH. Takes a few seconds.
#
# gen_table.py drafts the rows from the records that gen_common.py reads, and
# reports on stderr how many it wrote and how many records it skipped (it
# should skip none). An LLVM operand class that it doesn't know needs a case
# in its `cls_kind`, and, if it has new semantics, a kind of operand in
# decode_table.rhm. The round-trip tests then check the rows against LLVM's
# assembler and disassembler.
set -e
if [ $# -ne 2 ] || { [ "$2" != sve ] && [ "$2" != sme ]; }; then
  echo "usage: $0 <llvm-project> sve|sme" >&2
  exit 2
fi
llvm="$1"
which="$2"
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
llvm-tblgen --dump-json \
  -I "$llvm/llvm/include" -I "$llvm/llvm/lib/Target/AArch64" \
  "$llvm/llvm/lib/Target/AArch64/AArch64.td" -o "$tmp/records.json"
python3 "$here/gen_table.py" "$which" "$tmp/records.json" > "$tmp/rows"

echo '#lang rhombus/static'
echo
if [ "$which" = sve ]; then
  cat <<'EOF'
// The encodings of SVE and SVE2 instructions, as rows of `decode_table.rhm`.
// The rows follow the Arm ARM's encodings; they were drafted from LLVM's
// TableGen records by `gen/regen-tables.sh` (which regenerates this
// module), and are checked against LLVM's assembler and disassembler by the
// round-trip tests.
//
// Derived from the LLVM Project, which is under the Apache License v2.0 with
// LLVM Exceptions; see `LICENSE-LLVM.txt`, at the root of Rhobin's
// repository, or https://llvm.org/LICENSE.txt.
// SPDX-License-Identifier: MIT AND Apache-2.0 WITH LLVM-exception
EOF
else
  cat <<'EOF'
// The encodings of SME and SME2 instructions (and of SVE2.1 instructions in
// the SME encoding space), as rows of `decode_table.rhm`. The rows follow the
// Arm ARM's encodings; they were drafted from LLVM's TableGen records by
// `gen/regen-tables.sh` (which regenerates this module), and are checked
// against LLVM's assembler and disassembler by the round-trip tests.
//
// Derived from the LLVM Project, which is under the Apache License v2.0 with
// LLVM Exceptions; see `LICENSE-LLVM.txt`, at the root of Rhobin's
// repository, or https://llvm.org/LICENSE.txt.
// SPDX-License-Identifier: MIT AND Apache-2.0 WITH LLVM-exception
EOF
fi
echo
echo 'export:'
echo "  ${which}_rows"
echo
echo "def ${which}_rows :: List:"
echo '  ['
cat "$tmp/rows"
echo '  ]'
