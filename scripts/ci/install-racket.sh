#!/usr/bin/env bash
# Installs Racket with Rhombus from an official Rhombus release (the "Rhombus + Racket minimal"
# distribution), and then the packages from outside this repository that its packages depend on.
# Everything goes in one directory, so that CI can cache it. Linux only (x86_64 or aarch64).
#
# Usage: install-racket.sh <dir>   (dir must not exist yet)
set -euo pipefail

# The Rhombus release, the Racket version that it's built on, and its installers with their
# SHA-256s.
RHOMBUS_VERSION=1.1
RHOMBUS_RACKET_VERSION=9.3
arch=$(uname -m)
case "$arch" in
  x86_64) sha=fe0aedda637d19f1dbbbe3647e57e6c56d4b157beeefc4228b733e6fcfad0da2 ;;
  aarch64) sha=825a472dacc61985a0f805e1dc51768912b5b8e6b63cf615f918deb350c60b48 ;;
  *)
    echo "unsupported architecture: $arch" >&2
    exit 1
    ;;
esac
installer=rhombus+racket-minimal-$RHOMBUS_VERSION+$RHOMBUS_RACKET_VERSION-$arch-linux-cs.sh
url=https://download.rhombus-lang.org/releases/$RHOMBUS_VERSION/installers/$installer

# The `deps` and `build-deps` of the `info.rkt` files that aren't packages of this repository.
# One that's missing here is still installed along with them, but isn't cached.
packages=(profile-lib rhombus rhombus-ffi rhombus-scribble-lib)

dir=${1:?usage: install-racket.sh <dir>}
[[ ! -e "$dir" ]] || { echo "$dir already exists" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
echo "downloading $url"
curl -fsSL --retry 3 -o "$tmp/$installer" "$url"
echo "$sha  $tmp/$installer" | sha256sum --check
sh "$tmp/$installer" --create-dir --in-place --dest "$dir"

"$dir/bin/racket" --version
"$dir/bin/raco" pkg install --installation --auto --batch --no-docs -j "$(nproc)" "${packages[@]}"
