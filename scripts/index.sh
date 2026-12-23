#!/usr/bin/env bash
# Writes dist/{Packages,Packages.gz,Release,InRelease} over the .debs in dist, signed by the only key in the keyring.
set -euo pipefail
cd "$(dirname "$0")/../dist"

# apt asks for <base>/stable/<file>: the release tagged stable is that folder.
apt-ftparchive packages . | sed 's|^Filename: \./|Filename: stable/|' > Packages
[ "$(grep -c '^Filename: stable/tomrade_' Packages)" = 2 ] || { echo "Packages does not list both architectures" >&2; exit 1; }
gzip -9nk Packages
apt-ftparchive -o APT::FTPArchive::Release::Origin=Tomrade -o APT::FTPArchive::Release::Label=Tomrade \
  -o APT::FTPArchive::Release::Suite=stable -o "APT::FTPArchive::Release::Architectures=amd64 arm64" \
  release . > /tmp/Release
mv /tmp/Release Release
gpg --batch --yes --clearsign --digest-algo SHA512 -o InRelease Release
# A file, not a pipe: gpgv reads the keyring more than once.
gpg --dearmor < ../tomrade.asc > /tmp/tomrade.gpg
gpgv --keyring /tmp/tomrade.gpg InRelease
