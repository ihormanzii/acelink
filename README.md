# Ace Link for Apple Silicon

Ace Link opens `acestream://` and magnet links in a macOS media player such as VLC or IINA. This fork of [blaise-io/acelink](https://github.com/blaise-io/acelink) runs the engine and live relay on **Linux ARM64** inside Docker Desktop. The menu bar app runs natively on Apple Silicon.

## What changed in 3.5.0

- Restored the original Docker port bindings. **While the engine is running, Docker publishes 6878 (engine and control API) and 6888 (relay and statistics) on all host interfaces.** Use only on a trusted network. No sharing password or switch is provided. Do not forward either port on your router.
- Open `http://<Mac-IP>:6888/live` in VLC on a TV. The link uses the last valid channel ID requested through the live relay. Reopen the same link after changing channels. For a stable address, reserve the Mac's IPv4 address on your router.
- Start a live channel on the Mac first. You can quit VLC on the Mac after the TV connects to the relay. Keep Ace Link open and your Mac awake. Direct engine and magnet playback bypass the relay.

## Changes in 3.4.8

- Simplified sleep and network monitoring, stream statistics decoding and version checks for Docker cleanup.

- The menu bar uses the native macOS progress indicator while waiting for Docker.

- Ace Link checks the selected player before starting a container. Preparing the image on first launch still works without a player.

- The browser player uses Video.js 10.10.0 with its HLS adapter and retains automatic retries.
- Updated Swift imports, URL handling and logging. The installer uses the async macOS API to register Ace Link. macOS 15 remains supported.

## Earlier changes in 3.4

- The Docker download prompt and its separator now hide together. Settings and playback share the same defaults and player lookup. Existing preferences are preserved.

- Menu updates check for the Docker executable without starting a subprocess. Old images are checked once per app session.
- The manual live buffer setting now reaches the engine. Build diagnostics retain only the last 8 KiB. A cancelled playback request no longer leaves a newly started engine idle.
- Stream links from the clipboard, URL handler and history share the same hash validation. Ace Link no longer logs incoming URLs. Local HTTP requests use one ephemeral session.

- After verifying the current image, Ace Link keeps the most recent older ARM64 version for rollback and removes unused older numbered tags from `ihormanzii/acelink-arm64`. It skips other repositories, custom tags, newer versions and images referenced by running or stopped containers. No global Docker cleanup is performed.

- After waking from sleep or switching networks, Ace Link checks the live relay and reopens a previously connected stream once if the player disconnected. A healthy connection stays open. Quitting the player or choosing another stream cancels recovery. Browser and magnet playback bypass this mechanism.

- **Settings…** (⌘,) opens a SwiftUI window for player selection, live buffer, idle shutdown and menu statistics. The buffer can be set to 2–30 seconds. It applies the next time the engine starts.
- The menu shows engine download and upload rates in kB/s, connected peers and container memory in MiB. It updates every two seconds while the menu is open. Rates and peers refer to the latest live session through the relay. A dash means unavailable. Direct playback and browser sessions bypass the relay.
- The app uses Swift 6 language mode with complete concurrency checking in Debug and Release. Both builds were tested with Apple Swift 6.4.4 and Xcode 27.3.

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

Quit Ace Link, download the latest successful build and replace the app in Applications. On first launch, Ace Link builds `ihormanzii/acelink-arm64:3.5.0` locally if it is missing. The latest previous ARM64 version stays available for rollback. The app starts the container when you open a stream.

### Troubleshooting

- **The artifact is missing.** Check that you are signed in to GitHub. Artifacts expire after 90 days. A maintainer can run the workflow again.
- **The image build failed.** Check that Docker Desktop is running, your Mac can reach Docker Hub and there is enough disk space. Open the stream again to retry.
- **Another app opens your links.** Quit older copies and use **Open stream from clipboard** in the Ace Link menu.

## Build from source (optional)

Developers building the app locally need [full Xcode](https://apps.apple.com/app/xcode/id497799835) with Swift 6 and the macOS 15 SDK or later. Open Xcode once to finish setup. Quit Ace Link before installing.

```sh
git clone https://github.com/ihormanzii/acelink.git && cd acelink && make install
```

For an existing clone, use `git pull --ff-only && make install`. The installer builds the app, checks its signature and requests the `acestream://` URL scheme. Run `make release` to create a local DMG and checksum in `dist/`. GitHub Actions uses the same packaging steps and uploads only those two files.

## Standalone server

For server-only use, you need Git, Make and Docker with Linux ARM64 support. You can skip the macOS app build. From the repository directory, run `make docker` once if the app has not already built the image. Quit the menu bar app to free ports 6878 and 6888, then start the server.

```sh
docker run --platform linux/arm64 --pull=never --rm --init \
  -p 6878:6878 -p 6888:6888 \
  "ihormanzii/acelink-arm64:$(cat VERSION)"
```

| Purpose | Local URL |
| --- | --- |
| Live playback with reconnection | `http://127.0.0.1:6888/live?id=<40-hex-content-id>` |
| Direct engine playback | `http://127.0.0.1:6878/ace/getstream?id=<content-id>` |
| Magnet playback | `http://127.0.0.1:6878/ace/getstream?infohash=<infohash>` |
| Browser player | `http://127.0.0.1:6878/webui/player/<content-id>` |
| Relay statistics | `http://127.0.0.1:6888/stats` |
| Engine version | `http://127.0.0.1:6878/webui/api/service?method=get_version` |

For local-only standalone use, replace the publish flags with `-p 127.0.0.1:6878:6878 -p 127.0.0.1:6888:6888`. For a custom configuration, add `-v "$PWD/acestream.conf:/opt/acestream/acestream.conf:ro"` before the image name. Keep `--bind-all` inside the container so Docker can forward requests.

## Recovery and resource use

- The relay retries an interrupted live source or a read stalled for 12 seconds. Retry delays are 1, 2, 4, 8, 8 and 8 seconds. A sustained connection resets the retry counter. The container also restarts the engine after a crash.
- Files with a known length and partial responses are passed through once. Magnet links go directly to the engine. The browser player uses its own Video.js retry logic.
- For relay playback, the app polls every 3 seconds and stops the container after 90 seconds of confirmed inactivity by default. Choose 30 seconds, 90 seconds, 5 minutes or Never in Settings. Quitting the Mac player leaves live relay sessions running until the idle timeout. Quitting Ace Link stops the container. Standalone mode has no idle shutdown.
- The default live buffer is 6 seconds. The configured 64 MiB live cache is not a total memory limit. Long sessions can consume more memory.
- If Docker stops, the player disconnects, or retries run out, reopen the stream link.

## Verification

Run the first-launch checks on macOS with Xcode. They use the real Swift Docker services with a simulated CLI, then test the installer in a temporary folder. The tests cover first build, reuse, version upgrades, architecture mismatch, failed builds and retry. They do not need Docker Desktop.

```sh
make app
bash Tests/test-launch.sh
```

After building the Docker image, run these checks from the repository directory.

```sh
sh test-arm64.sh
# Optional, with Go installed locally
go test -race relay.go stats.go relay_test.go
go vet relay.go stats.go relay_test.go
```

The smoke test starts a temporary container on random loopback ports and checks engine health, AArch64 architecture, the access token, player page and idle relay. The Go tests cover MPEG-TS recovery, finite files, HTTP byte ranges, the retry limit, playback session tracking and statistics decoding.

## Components and limitations

The Dockerfile pins Go 1.27.5, Alpine 3.25.1 and a digest-pinned [jopsis/acestream](https://github.com/jopsis/docker-acestream-aceserve) v3.2.17-fix image for the Android ARM64 engine and libraries. The engine includes legacy Python 3.8.1. Replacing it requires a compatible engine build. The browser player loads [Video.js 10.10.0](https://www.npmjs.com/package/@videojs/cdn/v/10.10.0) from jsDelivr with integrity checks on both entry modules.

The engine can log attestation failures and a missing WebRTC library (`libwilhelm.so`). Live playback and reconnection were tested with VLC. WebRTC support is unverified.

## Credits and license

Based on [Ace Link by Blaise Kal](https://github.com/blaise-io/acelink). See the [MIT license](LICENSE) for the project code. Third-party components retain their respective licenses.
