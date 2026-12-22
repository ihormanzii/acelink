FROM golang:1.27.5-alpine3.25@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS builder
COPY relay.go stats.go /src/
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /relay /src/relay.go /src/stats.go
FROM jopsis/acestream:v3.2.17-fix@sha256:506c4215115d8b0ac1e24f4c67c954f0dbf86e4b4ea508582e497d8c920e9933 AS engine
FROM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e
RUN test "$(uname -m)" = aarch64 && mkdir -p /opt/acestream /acelink
COPY --from=engine /system /system
COPY --from=engine /acestream /acestream
WORKDIR /acestream
ENV ACESTREAM_HOME=/acestream ANDROID_ROOT=/system ANDROID_DATA=/data TEMP=/tmp \
    PYTHONHOME=/acestream/python \
    PYTHONPATH=/acestream/python/lib/stdlib:/acestream/python/lib/modules:/acestream/data:/acestream/modules.zip:/acestream/eggs-unpacked:/acestream/lib \
    LD_LIBRARY_PATH=/system/lib64:/system/lib:/acestream/python/lib
# Drop the vendor's verbose debugging defaults.
RUN : > /acestream/acestream.conf
COPY player.html data/webui/html/player.html
COPY acestream.conf /opt/acestream/acestream.conf
COPY --from=builder /relay /usr/local/bin/relay
EXPOSE 6878 6888 8621
ENTRYPOINT ["/usr/local/bin/relay"]
HEALTHCHECK --interval=30s --start-period=15s --timeout=5s CMD wget -qO- 'http://127.0.0.1:6878/webui/api/service?method=get_version' | grep -Eq '"error":[[:space:]]*null'
