#!/bin/bash
set -euo pipefail
input=dist
version=$(cat VERSION)
mkdir -p dist
mkdir -p builds
stage=$(mktemp -d builds/dmg.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/Ace Link.app"
ditto 'builds/DerivedData/Build/Products/Release/Ace Link.app' "$app"
plist="$app/Contents/Info.plist"
test "$(plutil -extract CFBundleShortVersionString raw "$plist")" = "$version"
resources="$app/Contents/Resources"
cmp LICENSE "$resources/LICENSE"
for file in Dockerfile relay.go stats.go player.html acestream.conf .dockerignore; do
    cmp "$file" "$resources/Docker/$file"
done
test -z "$(find "$app" -type f \( -name '*.tar*' -o -name '*.apk' -o -name '*.so' -o -name '*.zip' \) -print)"
test "$(du -sk "$app" | cut -f1)" -lt 10240
codesign --verify --strict --deep "$app"
lipo -verify_arch arm64 "$app/Contents/MacOS/Ace Link"
ln -s /Applications "$stage/Applications"
dmg="$input/Ace-Link-arm64.dmg"
hdiutil create -volname "Ace Link $version" -srcfolder "$stage" -ov -format UDZO "$dmg"
hdiutil verify "$dmg"
(cd "$input" && shasum -a 256 Ace-Link-arm64.dmg > SHA256SUMS)
