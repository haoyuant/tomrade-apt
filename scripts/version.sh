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

# No release yet reads as nothing published; any other failure stops here.
if gh release view stable --json assets -q '.assets[].name' > /tmp/assets 2> /tmp/error; then
  have=""
  if grep -qx Packages /tmp/assets; then
    gh release download stable -p Packages -O /tmp/Packages --clobber
    have="$(sed -n 's/^Version: //p' /tmp/Packages | sort -Vu | tail -n 1)"
  fi
elif grep -q "release not found" /tmp/error; then
  have=""
else
  cat /tmp/error >&2
  exit 1
fi
if [ -n "$have" ] && ! dpkg --compare-versions "$want" gt "$have"; then
  echo "The repository is at $have; the newest is $want." >&2
  exit 0
fi
echo "$want"
