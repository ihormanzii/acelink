#!/bin/bash
# Exercise the app's real Docker services and bundle lookup with an isolated Docker CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export FAKE_DOCKER="$root/state"
mkdir -p "$FAKE_DOCKER" "$root/bin"
cat > "$root/bin/docker" <<'DOCKER'
#!/bin/bash
set -eu
case "$1" in
    version) echo 1 ;;
    image)
        test "$2" = inspect
        cat "$FAKE_DOCKER/${5##*:}"
        ;;
    build)
        test "$2 $3 $4" = "--platform linux/arm64 --load"
        test "$6" = --tag
        test "$7" = "ihormanzii/acelink-arm64:$EXPECTED_VERSION"
        for file in Dockerfile relay.go stats.go player.html acestream.conf .dockerignore; do
            test -f "$8/$file"
        done
        echo "$7" >> "$FAKE_DOCKER/builds"
        if [ "${FAIL_BUILD:-0}" = 1 ]; then exit 1; fi
        echo linux/arm64 > "$FAKE_DOCKER/$EXPECTED_VERSION"
        ;;
    *) exit 2 ;;
esac
DOCKER
chmod +x "$root/bin/docker"
app="$root/Launch Check.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cp -R "builds/DerivedData/Build/Products/Release/Ace Link.app/Contents/Resources/Docker" "$app/Resources/"
swiftc -swift-version 6 -strict-concurrency=complete -warnings-as-errors -parse-as-library \
    Tests/LaunchCheck.swift 'Ace Link/AppConstants.swift' \
    'Ace Link/Extensions/'{AppError,Process,Pipe}.swift \
    'Ace Link/Services/'{DockerEngine,DockerImage,WaitFor}.swift -o "$app/MacOS/Check"
run() {
    export EXPECTED_VERSION="$1"
    plutil -create xml1 "$app/Info.plist"
    plutil -insert CFBundleExecutable -string Check "$app/Info.plist"
    plutil -insert CFBundleShortVersionString -string "$1" "$app/Info.plist"
    PATH="$root/bin:$PATH" "$app/MacOS/Check" "$1" "$2"
    echo "PASS $1 $2"
}
version=$(cat VERSION)
export FAIL_BUILD=0
run 0.0.1 build
run 0.0.1 reuse
run "$version" build
run "$version" reuse
test "$(wc -l < "$FAKE_DOCKER/builds")" -eq 2
test -e "$FAKE_DOCKER/0.0.1"
echo linux/amd64 > "$FAKE_DOCKER/$version"
run "$version" build
rm "$FAKE_DOCKER/$version"
FAIL_BUILD=1 run "$version" failure
run "$version" build
run "$version" reuse

# Exercise the actual installer without registering an app or touching /Applications.
staging="$root/staging"
installed="$staging/Applications/Ace Link.app"
sh scripts/install.sh "$staging"
test "$(plutil -extract CFBundleShortVersionString raw "$installed/Contents/Info.plist")" = "$version"
plutil -replace CFBundleShortVersionString -string 0.0.1 "$installed/Contents/Info.plist"
touch "$installed/Contents/Resources/obsolete"
codesign --force --sign - --timestamp=none "$installed"
sh scripts/install.sh "$staging"
codesign --verify --deep --strict "$installed"
test ! -e "$installed/Contents/Resources/obsolete"
test "$(plutil -extract CFBundleShortVersionString raw "$installed/Contents/Info.plist")" = "$version"
echo "PASS staged install and upgrade"

swiftc -swift-version 6 -strict-concurrency=complete -warnings-as-errors -parse-as-library \
    Tests/RecoveryCheck.swift 'Ace Link/AppConstants.swift' 'Ace Link/Services/PlaybackRecovery.swift' -o "$root/recovery"
"$root/recovery"
