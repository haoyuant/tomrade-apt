#!/usr/bin/env bash
# Prints the package version to publish, or nothing when the repository has it already.
set -euo pipefail
cd "$(dirname "$0")/.."

latest="$(curl -fsSL --retry 5 --retry-all-errors https://download.tomrade.com/latest-linux.yml | sed -n 's/^version: *//p' | tr -d "'\"\r")"
if [[ ! "$latest" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "latest-linux.yml names no stable version: '$latest'" >&2
  exit 1
fi
want="$latest-$(cat REVISION)"

# What apt users see now. A repository whose index does not hold together (an upload that failed halfway) counts
# as having nothing, so the next run publishes it again. No release yet is nothing too; any other failure stops here.
have=""
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
if gh release view stable --json assets -q '.assets[].name' > "$tmp/assets" 2> "$tmp/error"; then
  if grep -qx Packages "$tmp/assets" && grep -qx InRelease "$tmp/assets"; then
    gh release download stable -p Packages -p InRelease -D "$tmp"
    gpg --dearmor < tomrade.asc > "$tmp/key.gpg"
    sum="$(sha256sum "$tmp/Packages" | cut -d' ' -f1)"
    if gpgv --keyring "$tmp/key.gpg" --output "$tmp/index" "$tmp/InRelease" 2> /dev/null && grep -qE "^ $sum +[0-9]+ Packages$" "$tmp/index"; then
      have="$(sed -n 's/^Version: //p' "$tmp/Packages" | sort -Vu | tail -n 1)"
    else
      echo "::warning::The published index does not match its signature; publishing again" >&2
    fi
  fi
elif ! grep -q "release not found" "$tmp/error"; then
  cat "$tmp/error" >&2
  exit 1
fi
if [ -n "$have" ] && ! dpkg --compare-versions "$want" gt "$have"; then
  echo "::notice::Nothing to publish: the repository is at $have, the newest is $want." >&2
  exit 0
fi
echo "$want"
