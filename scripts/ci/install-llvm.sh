#!/usr/bin/env bash
# Installs the LLVM tools that the tests use, from apt.llvm.org (on Debian or Ubuntu), and checks
# that they're all there, since the tests silently skip the checks whose tools are missing. Runs
# apt-get through sudo unless it runs as root.
#
# On GitHub Actions, it puts the tools first on PATH for the job's later steps.
#
# Usage: install-llvm.sh
set -euo pipefail

# The LLVM release that the libraries follow (see CLAUDE.md).
LLVM_MAJOR=23

# Every LLVM tool that a test looks for on PATH.
tools=(ld.lld llvm-as llvm-bcanalyzer llvm-cxxfilt llvm-dis llvm-mc llvm-objdump llvm-readelf
  obj2yaml opt)

sudo=
[[ "$(id -u)" == 0 ]] || sudo=sudo
# shellcheck source=/dev/null
codename=$(source /etc/os-release && echo "$VERSION_CODENAME")
keyring=/etc/apt/keyrings/apt.llvm.org.asc
$sudo install -d -m 755 /etc/apt/keyrings
curl -fsSL --retry 3 https://apt.llvm.org/llvm-snapshot.gpg.key | $sudo tee "$keyring" >/dev/null
echo "deb [signed-by=$keyring] https://apt.llvm.org/$codename/" \
  "llvm-toolchain-$codename-$LLVM_MAJOR main" |
  $sudo tee /etc/apt/sources.list.d/apt.llvm.org.list >/dev/null
$sudo apt-get update -q
$sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
  "llvm-$LLVM_MAJOR" "lld-$LLVM_MAJOR"

bin_dir=/usr/lib/llvm-$LLVM_MAJOR/bin
for tool in "${tools[@]}"; do
  [[ -x "$bin_dir/$tool" ]] || { echo "LLVM $LLVM_MAJOR's packages have no $tool" >&2; exit 1; }
done
if [[ -n "${GITHUB_PATH:-}" ]]; then
  echo "$bin_dir" >> "$GITHUB_PATH"
else
  echo "put $bin_dir first on PATH to use these tools"
fi
"$bin_dir/llvm-mc" --version
