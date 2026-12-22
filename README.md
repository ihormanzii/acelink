# Ace Link for Apple Silicon

Ace Link opens `acestream://` and magnet links in a macOS media player such as VLC or IINA. This fork of [blaise-io/acelink](https://github.com/blaise-io/acelink) runs the engine and live relay on **Linux ARM64** inside Docker Desktop. The menu bar app runs natively on Apple Silicon.

## Install on a Mac

This fork is distributed as source code. **`make install` builds the app and Docker image locally** and installs Ace Link in `/Applications`. The Homebrew cask installs the original upstream app.

### Requirements

- An Apple Silicon Mac running macOS 12 or later. Check that your macOS version also supports the versions of Xcode and Docker Desktop you install.
- [Full Xcode](https://apps.apple.com/app/xcode/id497799835). Open it once to complete setup. The standalone Command Line Tools lack the Xcode build system used by the app.
- [Docker Desktop for Apple Silicon](https://www.docker.com/products/docker-desktop/). Start it and wait for the engine to be ready.
- A media player such as [VLC](https://www.videolan.org/vlc/) or [IINA](https://iina.io/).

The first build needs internet access to fetch the repository, base images and engine. Docker builds the Go relay inside the container, so you can skip installing Go on your Mac.

### First installation

Quit any running copy of Ace Link. The installer replaces an existing Ace Link app in `/Applications`. Open Terminal and run

```sh
git clone https://github.com/ihormanzii/acelink.git && cd acelink && make install
```

If you already have a clone, run `make install` from the repository directory instead.

The installer verifies the local signature, launches the menu bar app and requests the `acestream://` URL scheme. Confirm the switch if macOS prompts you. Your default magnet link handler stays unchanged. The app is locally signed without Apple notarization.

### Play a stream

1. Select **Change media player…** in the Ace Link menu.
2. Open an `acestream://` link, or copy one and choose **Open stream from clipboard** in the menu.

The app starts the local container `acelink-arm64-v2` on demand. The image tag comes from [VERSION](VERSION). If Docker Desktop loses the local image, quit Ace Link, run `make docker` in the repository directory and reopen the app.

### Update

Quit Ace Link and start Docker Desktop. From the directory where you cloned this fork, run

```sh
git pull --ff-only && make install
```

### Troubleshooting

- **Xcode build fails.** Run `xcodebuild -version`. If it reports that the active developer directory is a Command Line Tools instance, select the installed Xcode version in **Xcode → Settings → Locations → Command Line Tools**.
- **Docker is unavailable.** Run `docker version` and check that it shows both client and server information.
- **Another app opens your links.** Quit older copies of Ace Link and rerun `make install` to request the URL scheme again.

## Standalone server

For server-only use, you need Git, Make and Docker with Linux ARM64 support. You can skip the macOS app build. From the repository directory, run `make docker` once if you have not already built the image. Quit the menu bar app to free ports 6878 and 6888, then start the server.

```sh
docker run --platform linux/arm64 --pull=never --rm --init \
  -p 127.0.0.1:6878:6878 -p 127.0.0.1:6888:6888 \
  "ihormanzii/acelink-arm64:$(cat VERSION)"
```

| Purpose | Local URL |
| --- | --- |
| Live playback with reconnection | `http://127.0.0.1:6888/live?id=<40-hex-content-id>` |
| Direct engine playback | `http://127.0.0.1:6878/ace/getstream?id=<content-id>` |
| Magnet playback | `http://127.0.0.1:6878/ace/getstream?infohash=<infohash>` |
| Browser player | `http://127.0.0.1:6878/webui/player/<content-id>` |
| Engine version | `http://127.0.0.1:6878/webui/api/service?method=get_version` |

Keep both ports bound to localhost. For a custom configuration, add `-v "$PWD/acestream.conf:/opt/acestream/acestream.conf:ro"` before the image name. Keep `--bind-all` inside the container so Docker can forward requests.

## Recovery and resource use

- The relay retries an interrupted live source or a read stalled for 12 seconds. Retry delays are 1, 2, 4, 8, 8 and 8 seconds. A sustained connection resets the retry counter. The container also restarts the engine after a crash.
- Files with a known length and partial responses are passed through once. Magnet links go directly to the engine. The browser player uses its own Video.js retry logic.
- For relay playback, the app polls every 15 seconds and stops the container after at least 90 seconds of confirmed inactivity. Quitting the player also stops the app-managed container. Standalone mode has no idle shutdown.
- The default live buffer is 6 seconds. The configured 64 MiB live cache is not a total memory limit. Long sessions can consume more memory.
- If Docker stops, the player disconnects, or retries run out, reopen the stream link.

## Verification

After building the image, run these checks from the repository directory.

```sh
sh test-arm64.sh
# Optional, with Go installed locally
go test relay.go relay_test.go
```

The smoke test starts a temporary container on random loopback ports and checks engine health, AArch64 architecture, the access token, player page and idle relay. The Go tests simulate an interrupted MPEG-TS stream and verify that finite files are never replayed.

## Components and limitations

The Dockerfile uses Alpine 3.25.1 and a digest-pinned [jopsis/acestream](https://github.com/jopsis/docker-acestream-aceserve) v3.2.17-fix image for the Android ARM64 engine and libraries. The engine includes legacy Python 3.8.1. Replacing it requires a compatible engine build. The browser player loads Video.js 8.24.1 from jsDelivr with integrity checks.

The engine can log attestation failures and a missing WebRTC library (`libwilhelm.so`). Live playback and reconnection were tested with VLC. WebRTC support is unverified.

## Credits and license

Based on [Ace Link by Blaise Kal](https://github.com/blaise-io/acelink). See the [MIT license](LICENSE) for the project code. Third-party components retain their respective licenses.
