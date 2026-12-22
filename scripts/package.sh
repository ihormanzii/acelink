#!/bin/bash
set -euo pipefail
# Run on macOS after make app. The Linux job supplies the tested image and tag.
input=${1:-dist}
version=$(cat VERSION)
image=$(cat "$input/image.txt")
test "$image" = "ihormanzii/acelink-arm64:$version"
(cd "$input" && shasum -a 256 -c image.sha256)
mkdir -p builds
stage=$(mktemp -d builds/dmg.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/Ace Link.app"
ditto 'builds/DerivedData/Build/Products/Release/Ace Link.app' "$app"
plist="$app/Contents/Info.plist"
test "$(plutil -extract CFBundleShortVersionString raw "$plist")" = "$version"
cp "$input/acelink-arm64.tar.gz" "$app/Contents/Resources/"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --deep "$app"
lipo -verify_arch arm64 "$app/Contents/MacOS/Ace Link"
ln -s /Applications "$stage/Applications"
dmg="$input/Ace-Link-arm64.dmg"
hdiutil create -volname "Ace Link $version" -srcfolder "$stage" -ov -format UDZO "$dmg"
hdiutil verify "$dmg"
(cd "$input" && shasum -a 256 Ace-Link-arm64.dmg acelink-arm64.tar.gz > SHA256SUMS)
