#!/bin/sh
set -eu
export DOCKER_DEFAULT_PLATFORM=linux/arm64
image="ihormanzii/acelink-arm64:$(cat VERSION)"
test "$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image")" = linux/arm64
id=$(docker run --pull=never -d --rm -p 127.0.0.1::6878 -p 127.0.0.1::6888 "$image" --access-token=probe --live-buffer-time=11)
trap 'docker stop -t 2 "$id" >/dev/null' EXIT
base=http://$(docker port "$id" 6878/tcp)
for attempt in $(seq 1 30); do
    if [ "$(docker inspect -f '{{.State.Health.Status}}' "$id")" = healthy ]; then break; fi
    sleep 1
done
test "$(docker inspect -f '{{.State.Health.Status}}' "$id")" = healthy
test "$(docker exec "$id" od -An -tx1 -j18 -N2 /acestream/python/bin/python | tr -d ' ')" = b700
curl -fsS "$base/webui/api/service?method=get_version" | grep -F '3.2.17'
curl -fsS "$base/webui/app/probe/server" | grep -E '"access_token": "[^"]{64}"' >/dev/null
page=$(curl -fsS "$base/webui/player/0123456789012345678901234567890123456789")
for marker in '/ace/manifest.m3u8?id=0123456789012345678901234567890123456789' '/media/hlsjs-video.js' '<video-player>'; do
    printf '%s\n' "$page" | grep -Fq "$marker"
done
test "$(curl -fsS -o /dev/null -w "%{http_code}" "http://$(docker port "$id" 6888/tcp)/clients")" = 204
test "$(curl -sS -o /dev/null -w "%{http_code}" "http://$(docker port "$id" 6888/tcp)/live")" = 404
curl -fsS "http://$(docker port "$id" 6888/tcp)/stats" | grep -E '"memory_bytes":[1-9][0-9]*'
