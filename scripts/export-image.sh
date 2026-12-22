#!/bin/bash
set -euo pipefail
mkdir -p dist
image="ihormanzii/acelink-arm64:$(cat VERSION)"
echo "$image" > dist/image.txt
docker save "$image" | gzip -1 > dist/acelink-arm64.tar.gz
(cd dist && shasum -a 256 acelink-arm64.tar.gz > image.sha256)
docker load --quiet --input dist/acelink-arm64.tar.gz
test "$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image")" = linux/arm64
