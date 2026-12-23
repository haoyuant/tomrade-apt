#!/usr/bin/env bash
# build.sh <version-revision> <amd64|arm64>: packs the published AppImage as dist/tomrade_<version>_<arch>.deb.
set -euo pipefail
cd "$(dirname "$0")/.."

package="$1" arch="$2" version="${1%-*}"
case "$arch" in
  amd64) name="Tomrade-$version-linux-x86_64.AppImage" ;;
  arm64) name="Tomrade-$version-linux-arm64.AppImage" ;;
  *) echo "Unknown architecture $arch" >&2; exit 1 ;;
esac
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# What people download, which must also be what the GitHub release holds.
curl -fsSL --retry 5 --retry-all-errors -o "$work/app" "https://download.tomrade.com/$version/$name"
sum="$(sha256sum "$work/app" | cut -d' ' -f1)"
listed="$(gh api "repos/haoyuant/tomrade/releases/tags/v$version" | jq -r --arg n "$name" '.assets[] | select(.name == $n) | .digest')"
if [ "sha256:$sum" != "$listed" ]; then
  echo "$name: downloaded sha256:$sum, the GitHub release has ${listed:-none}" >&2
  exit 1
fi

# The squashfs starts where the ELF runtime ends: after its section headers.
read -r shoff shentsize shnum < <(LC_ALL=C readelf -hW "$work/app" | awk -F: '
  /Start of section headers/ { o = $2 + 0 } /Size of section headers/ { s = $2 + 0 } /Number of section headers/ { n = $2 + 0 }
  END { print o, s, n }')
unsquashfs -quiet -no-progress -no-xattrs -o "$((shoff + shentsize * shnum))" -d "$work/app-dir" "$work/app"
echo "The AppImage holds:"; ls -A "$work/app-dir"

root="$work/root"
mkdir -p "$root/DEBIAN" "$root/opt" "$root/usr/share/applications"
for size in 256 512; do
  mkdir -p "$root/usr/share/icons/hicolor/${size}x$size/apps"
  convert "$work/app-dir/resources/app/assets/icon.png" -resize "${size}x$size" "$root/usr/share/icons/hicolor/${size}x$size/apps/tomrade.png"
done
# AppImage-only parts: the launcher, its entry and icons, and the libraries the package depends on instead.
rm -rf "$work/app-dir"/{AppRun,.DirIcon,usr} "$work/app-dir"/*.desktop
find "$work/app-dir" -maxdepth 1 \( -name '*.png' -o -name '*.svg' -o -type l \) -delete
mv "$work/app-dir" "$root/opt/Tomrade"
for f in tomrade chrome-sandbox resources/app/package.json; do
  [ -e "$root/opt/Tomrade/$f" ] || { echo "The AppImage's layout changed: no $f" >&2; exit 1; }
done
# Chromium wants its namespace helper setuid root; without it the app does not start on Ubuntu 24.04.
chmod -R u=rwX,go=rX "$root"
chmod 4755 "$root/opt/Tomrade/chrome-sandbox"

cat > "$root/usr/share/applications/tomrade.desktop" <<'ENTRY'
[Desktop Entry]
Type=Application
Name=Tomrade
Comment=Tasks, notes and agents, in one folder you own
Exec=/opt/Tomrade/tomrade %U
Icon=tomrade
Terminal=false
Categories=Office;
MimeType=x-scheme-handler/tomrade;
StartupWMClass=tomrade
ENTRY

cat > "$root/DEBIAN/control" <<CONTROL
Package: tomrade
Version: $package
Architecture: $arch
Maintainer: Tomrade <haoyuant@users.noreply.github.com>
Installed-Size: $(du -sk "$root/opt" | cut -f1)
Depends: libc6 (>= 2.34), libstdc++6, libasound2t64 | libasound2, libatk-bridge2.0-0t64 | libatk-bridge2.0-0, libatspi2.0-0t64 | libatspi2.0-0, libcups2t64 | libcups2, libdrm2, libgbm1, libgtk-3-0t64 | libgtk-3-0, libnotify4, libnss3, libsecret-1-0, libuuid1, libxkbcommon0, libxss1, libxtst6, xdg-utils
Section: utils
Priority: optional
Homepage: https://tomrade.com
Description: Local-first backlog workbench for you and your coding agents
 Plan work on a board, hand tickets to the coding agents you already use, and
 keep every project in a folder you own.
CONTROL

mkdir -p dist
dpkg-deb --root-owner-group -Zxz --build "$root" "dist/tomrade_${package}_$arch.deb"
