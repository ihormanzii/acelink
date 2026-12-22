#!/bin/sh
set -eu
app='builds/DerivedData/Build/Products/Release/Ace Link.app'
context="$app/Contents/Resources/Docker"
mkdir -p "$context"
cp Dockerfile relay.go stats.go player.html acestream.conf .dockerignore "$context/"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --deep "$app"
