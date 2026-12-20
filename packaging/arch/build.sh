#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out="$PWD/packaging/arch/out"
mkdir -p "$out"
recipe=packaging/arch/PKGBUILD
version=$(sed -n 's/^pkgver=//p' "$recipe")
name="applesmc-next-md82-$version"
git archive --prefix="$name/" --format=tar.gz -o "$out/$name.tar.gz" HEAD -- \
    Makefile dkms.conf applesmc sbs 45-apple LICENSE
hash=$(sha256sum "$out/$name.tar.gz")
sed "s/'SKIP'/'${hash%% *}'/" "$recipe" > "$out/PKGBUILD"
cd "$out"
PKGDEST="$out" SRCDEST="$out" makepkg --cleanbuild --clean
