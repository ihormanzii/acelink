#!/bin/sh
set -eu
root=${1:-}
src='builds/DerivedData/Build/Products/Release/Ace Link.app'
dir="$root/Applications"
app="$dir/Ace Link.app"
mkdir -p "$dir"
if [ -z "$root" ] && pgrep -x 'Ace Link' >/dev/null; then
    echo 'Quit Ace Link from the menu bar, then run make install again.' >&2
    exit 1
fi
if [ -L "$app" ] || { [ -e "$app" ] && [ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" != io.blaise.acelink ]; }; then
    echo "Cannot replace an unrelated app or symlink at $app" >&2
    exit 1
fi
stage=$(mktemp -d "$dir/.acelink.XXXXXXXX")
trap 'rm -rf "$stage/new"; rmdir "$stage" 2>/dev/null || true' EXIT
ditto "$src" "$stage/new"
codesign --verify --deep --strict "$stage/new"
lipo -verify_arch arm64 "$stage/new/Contents/MacOS/Ace Link"
if [ -d "$app" ]; then mv "$app" "$stage/previous"; fi
if ! mv "$stage/new" "$app"; then
    if [ -d "$stage/previous" ]; then mv "$stage/previous" "$app"; fi
    exit 1
fi
rm -rf "$stage/previous"
echo "Installed $app"
# Staged installs must not launch or register an application on the host.
[ -z "$root" ] || exit 0
open "$app"
swift -swift-version 6 -strict-concurrency=complete scripts/handler.swift "$app"
