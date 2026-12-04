#!/usr/bin/env bash
# Downloads the latest CodeTrail release tarball, checks it against SHA256SUMS and runs its
# install.sh. Arguments go to install.sh (default: per-user install into ~/.local).
#   curl -fsSL https://raw.githubusercontent.com/DamChan0/codetrail/main/dist/get.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/DamChan0/codetrail/main/dist/get.sh | bash -s -- --prefix DIR
set -euo pipefail

API=${CT_UPDATE_URL:-https://api.github.com/repos/DamChan0/codetrail/releases/latest}
for t in curl tar sha256sum; do
  command -v "$t" >/dev/null 2>&1 || { echo "error: $t is required" >&2; exit 1; }
done
[ "$(uname -s)-$(uname -m)" = Linux-x86_64 ] || { echo "error: releases are built for Linux x86_64 only" >&2; exit 1; }

urls=$(curl -fsSL -H "Accept: application/vnd.github+json" "$API" | grep -o '"browser_download_url": *"[^"]*"' | sed 's/.*"\([^"]*\)"$/\1/' || true)
tar_url=$(printf '%s\n' "$urls" | grep -E -- '-linux-x86_64\.tar\.gz$' | head -n1 || true)
sums_url=$(printf '%s\n' "$urls" | grep -E '/SHA256SUMS$' | head -n1 || true)
[ -n "$tar_url" ] && [ -n "$sums_url" ] || { echo "error: the latest release has no Linux tarball or SHA256SUMS" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
name=${tar_url##*/}
echo "downloading $name"
curl -fsSL -o "$tmp/$name" "$tar_url"
curl -fsSL -o "$tmp/SHA256SUMS" "$sums_url"
(cd "$tmp" && grep -E " [*]?${name//./\\.}\$" SHA256SUMS | sha256sum -c -) || { echo "error: checksum mismatch; nothing installed" >&2; exit 1; }
tar -xzf "$tmp/$name" -C "$tmp"
bash "$tmp/${name%.tar.gz}/install.sh" "$@"

if command -v dpkg-query >/dev/null 2>&1 && dpkg-query -W -f='${Status}' codetrail 2>/dev/null | grep -q 'install ok installed'; then
  echo
  echo "note: the codetrail .deb is also installed (/usr/bin/codetrail). Remove it so this copy is the one"
  echo "      that runs and can update itself:  sudo apt remove codetrail"
fi
