# Ace Link for Apple Silicon

Ace Link opens `acestream://` and magnet links in a macOS media player such as VLC or IINA. This fork of [blaise-io/acelink](https://github.com/blaise-io/acelink) runs the engine and live relay on **Linux ARM64** inside Docker Desktop. The menu bar app runs natively on Apple Silicon.

## Install on a Mac

[**Download Ace Link for Apple Silicon (.dmg)**](https://github.com/ihormanzii/acelink/releases/latest/download/Ace-Link-arm64.dmg) · [All releases and checksums](https://github.com/ihormanzii/acelink/releases)

1. Install [Docker Desktop for Apple Silicon](https://www.docker.com/products/docker-desktop/) and a media player such as VLC. Start Docker Desktop.
2. Quit any older copy of Ace Link. Open the DMG, drag **Ace Link** to **Applications**, then open the installed app.
3. Select **Change media player…** in the menu bar and open an `acestream://` link. The first stream takes a little longer while Ace Link imports the bundled ARM64 image into Docker.

The DMG includes the engine. You can skip the separate Docker archive, Git and Xcode. The app requires macOS 12 or later and a macOS version supported by Docker Desktop. It is ad hoc signed and has no Apple notarization. macOS may block the initial launch. See [Apple's guide to opening apps](https://support.apple.com/en-us/102445).

The app reuses the engine across streams and fetches history titles in the background. The Go relay keeps the player connection open during short live stream interruptions.

## Build from source (optional)

You need an Apple Silicon Mac, macOS 12 or later, Xcode with its command line tools, Docker Desktop and a media player. Use a macOS version supported by your installed Xcode and Docker Desktop.

Start Docker Desktop and quit any running copy of Ace Link. Run this once on a new Mac.

```sh
git clone https://github.com/ihormanzii/acelink.git && cd acelink && make install
```

Already cloned the repository? Run **`make install`** from its directory. To update later, quit Ace Link and run `git pull --ff-only && make install`.

The installer builds the ARM64 Docker image and macOS app, verifies the local signature, installs the app in `/Applications`, and launches it. If another app handles `acestream://`, macOS may ask you to confirm the switch. The installer leaves your magnet link preference unchanged. The app is locally signed without Apple notarization. The original Homebrew cask installs the upstream app.

1. Select **Change media player…** in the Ace Link menu.
2. Copy an Ace Stream link and select **Open stream**, or open an `acestream://` link directly.
3. If another app opens the link, test this build explicitly with `open -a '/Applications/Ace Link.app' 'acestream://YOUR_CONTENT_ID'`.

The app uses the versioned local image `ihormanzii/acelink-arm64:3.0.0` and starts a container named `acelink-arm64-v2`. Run `make docker` again after changing the image sources. Quit and reopen Ace Link to use the rebuilt image.

## Standalone server

Quit the menu bar app to free ports 6878 and 6888. Download [the Docker archive](https://github.com/ihormanzii/acelink/releases/latest/download/acelink-arm64.tar.gz) and load it with `docker load -i acelink-arm64.tar.gz`. Skip this step if you already built the image with `make docker` or opened a stream with the matching app. Use the tag shown by Docker for your release.

```sh
docker run --platform linux/arm64 --pull=never --rm --init \
  -p 127.0.0.1:6878:6878 -p 127.0.0.1:6888:6888 \
  ihormanzii/acelink-arm64:3.0.0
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

```sh
sh test-arm64.sh
# Optional, with Go installed locally
go test relay.go relay_test.go
```

The smoke test starts a temporary container on random loopback ports and checks engine health, AArch64 architecture, the access token, player page and idle relay. The Go tests simulate an interrupted MPEG-TS stream and verify that finite files are never replayed.

## Packaging and releases

GitHub Actions tests the relay and engine on Linux ARM64, exports the image, and builds the DMG on macOS. A push to master or a manual run produces downloadable workflow artifacts. Pushing a tag matching `v<VERSION>` also publishes the DMG, standalone Docker archive and SHA-256 checksums to GitHub Releases. No registry login is required.

For a local distribution build, run `make release` on Apple Silicon. Outputs go to `dist/`. Bump `VERSION` before publishing a changed engine so existing installations import the new tag.

## Components and limitations

The Dockerfile uses Alpine 3.25.1 and a digest-pinned [jopsis/acestream](https://github.com/jopsis/docker-acestream-aceserve) v3.2.17-fix image for the Android ARM64 engine and libraries. The engine includes legacy Python 3.8.1. Replacing it requires a compatible engine build. The browser player loads Video.js 8.24.1 from jsDelivr with integrity checks.

The engine can log attestation failures and a missing WebRTC library (`libwilhelm.so`). Live playback and reconnection were tested with VLC. WebRTC support is unverified.

## Credits and license

Based on [Ace Link by Blaise Kal](https://github.com/blaise-io/acelink). See the [MIT license](LICENSE) for the project code. Third-party components retain their respective licenses.
