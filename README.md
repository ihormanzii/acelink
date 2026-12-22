# Ace Link for Apple Silicon

Ace Link opens `acestream://` and magnet links in a macOS media player such as VLC or IINA. This fork of [blaise-io/acelink](https://github.com/blaise-io/acelink) runs the engine and live relay on **Linux ARM64** inside Docker Desktop. The menu bar app runs natively on Apple Silicon.

## What changed in 3.0.1

- **macOS Sequoia 15.0 or later is required.** The player picker and history menu use current AppKit APIs.
- Startup now uses Swift concurrency. If you open several links while Docker starts, Ace Link plays the last one.
- The relay handles interrupted live streams separately from files and byte-range requests. History titles are requested after the engine accepts the playlist entry.

## Install on a Mac

**Installing from a DMG requires no Xcode, Git or Terminal.** Use an Apple Silicon Mac running macOS Sequoia 15.0 or later with a version supported by [Docker Desktop](https://www.docker.com/products/docker-desktop/). Install a player such as [VLC](https://www.videolan.org/vlc/) or [IINA](https://iina.io/).

1. Start Docker Desktop and wait for it to be ready.
2. Sign in to GitHub and open [Ace Link DMG builds](https://github.com/ihormanzii/acelink/actions/workflows/macos.yml). Select a successful run on `master` and download **Ace-Link-macOS-arm64** under **Artifacts**. If there is no successful run yet, [build from source](#build-from-source-optional) or wait for the next successful build.
3. Extract the ZIP, open **Ace-Link-arm64.dmg** and drag **Ace Link** to **Applications**. Quit any older copy first. Eject the disk image and launch Ace Link from Applications.
4. On first launch, **Building…** appears in the menu bar. Keep Docker Desktop running and stay online. Docker fetches the dependencies and builds the ARM64 image on your Mac. Subsequent launches reuse the matching local image.

The DMG contains the signed app, Dockerfile, relay source and configuration. The engine is downloaded on your Mac. The app is ad hoc signed without Apple notarization, so macOS may require confirmation before opening it. The Homebrew cask installs the original upstream app.

### Play a stream

1. Select **Change media player…** in the Ace Link menu.
2. Open an `acestream://` link, or copy one and choose **Open stream from clipboard** in the menu.

The app starts the server container only when requested. If you delete the local image, reopen Ace Link or open a stream to rebuild it. The image tag comes from [VERSION](VERSION).

### Update

Quit Ace Link, download the latest successful build and replace the app in Applications. On first launch, Ace Link builds `ihormanzii/acelink-arm64:3.0.1` locally if it is missing. The previous image stays available for rollback. The app starts the container when you open a stream.

### Troubleshooting

- **The artifact is missing.** Check that you are signed in to GitHub. Artifacts expire after 90 days. A maintainer can run the workflow again.
- **The image build failed.** Check that Docker Desktop is running, your Mac can reach Docker Hub and there is enough disk space. Open the stream again to retry.
- **Another app opens your links.** Quit older copies and use **Open stream from clipboard** in the Ace Link menu.

## Build from source (optional)

Developers building the app locally need [full Xcode](https://apps.apple.com/app/xcode/id497799835). Open Xcode once to finish setup. Quit Ace Link before installing.

```sh
git clone https://github.com/ihormanzii/acelink.git && cd acelink && make install
```

For an existing clone, use `git pull --ff-only && make install`. The installer builds the app, checks its signature and requests the `acestream://` URL scheme. Run `make release` to create a local DMG and checksum in `dist/`. GitHub Actions uses the same packaging steps and uploads only those two files.

## Standalone server

For server-only use, you need Git, Make and Docker with Linux ARM64 support. You can skip the macOS app build. From the repository directory, run `make docker` once if the app has not already built the image. Quit the menu bar app to free ports 6878 and 6888, then start the server.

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
go test -race relay.go relay_test.go
go vet relay.go relay_test.go
```

The smoke test starts a temporary container on random loopback ports and checks engine health, AArch64 architecture, the access token, player page and idle relay. The Go tests cover MPEG-TS recovery, finite files, HTTP byte ranges and the retry limit.

## Components and limitations

The Dockerfile uses Alpine 3.25.1 and a digest-pinned [jopsis/acestream](https://github.com/jopsis/docker-acestream-aceserve) v3.2.17-fix image for the Android ARM64 engine and libraries. The engine includes legacy Python 3.8.1. Replacing it requires a compatible engine build. The browser player loads Video.js 8.24.1 from jsDelivr with integrity checks.

The engine can log attestation failures and a missing WebRTC library (`libwilhelm.so`). Live playback and reconnection were tested with VLC. WebRTC support is unverified.

## Credits and license

Based on [Ace Link by Blaise Kal](https://github.com/blaise-io/acelink). See the [MIT license](LICENSE) for the project code. Third-party components retain their respective licenses.
