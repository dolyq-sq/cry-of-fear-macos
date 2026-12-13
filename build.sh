#!/bin/bash
# Build a native macOS (Apple Silicon) Cry of Fear app from Xash3D FWGS sources.
#
# Requirements: macOS 11+, Xcode command line tools, git, python3.
#
# Usage:
#   ./build.sh                          # build engine+client, produce empty app bundle
#   ./build.sh --game-dir "/path/to/Cry of Fear"   # also copy game data into the bundle
#   ./build.sh --sdl2 "/path/SDL2.framework"       # use an existing SDL2 framework
#
# The game data (cryoffear/) is NOT included: get it from Steam (it is free) via
# SteamCMD (app id 223710) and pass it with --game-dir.

set -euo pipefail

ENGINE_REPO="https://github.com/SiemON-SMX/xash3d-fwgs-COF"
ENGINE_BRANCH="multiOS-TEST"
ENGINE_COMMIT="f37792ba93f5de50b1676a4fae7098c33f56ff0c"

CLIENT_REPO="https://github.com/SiemON-SMX/hlsdk-portable"
CLIENT_BRANCH="CryOfFear"
CLIENT_COMMIT="80b400b437f1f619ef8acae5b665f1a0a0965ef4"

SDL_VERSION="2.32.10"
SDL_URL="https://github.com/libsdl-org/SDL/releases/download/release-${SDL_VERSION}/SDL2-${SDL_VERSION}.dmg"

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$PWD/.build}"
OUT="${OUT:-$PWD/dist}"
GAME_DIR=""
SDL_DIR=""

while [ $# -gt 0 ]; do
	case "$1" in
		--game-dir) GAME_DIR="$2"; shift 2 ;;
		--sdl2)     SDL_DIR="$2"; shift 2 ;;
		-h|--help)  sed -n '2,16p' "$0"; exit 0 ;;
		*) echo "unknown option: $1" >&2; exit 1 ;;
	esac
done

mkdir -p "$WORK" "$OUT"

# --- SDL2 framework ---------------------------------------------------------
if [ -z "$SDL_DIR" ]; then
	SDL_DIR="$WORK/SDL2.framework"
	if [ ! -d "$SDL_DIR/Headers" ]; then
		echo "==> downloading SDL2 $SDL_VERSION"
		curl -fL --retry 3 -o "$WORK/SDL2.dmg" "$SDL_URL"
		hdiutil attach "$WORK/SDL2.dmg" -nobrowse -quiet
		cp -R "/Volumes/SDL2/SDL2.framework" "$SDL_DIR"
		hdiutil detach "/Volumes/SDL2" -quiet
		rm -f "$WORK/SDL2.dmg"
	fi
fi

# --- sources ---------------------------------------------------------------
prepare() { # dir repo branch commit patch
	if [ ! -d "$1" ]; then
		git clone --recursive -b "$3" "$2" "$1"
	fi
	git -C "$1" checkout -q "$4"
	git -C "$1" submodule update --init --recursive
	git -C "$1" checkout -q -- .          # drop previous patch, keep submodules
	git -C "$1" apply "$5"
}

echo "==> preparing sources"
prepare "$WORK/engine" "$ENGINE_REPO" "$ENGINE_BRANCH" "$ENGINE_COMMIT" "$HERE/patches/engine.patch"
prepare "$WORK/client" "$CLIENT_REPO" "$CLIENT_BRANCH" "$CLIENT_COMMIT" "$HERE/patches/client.patch"

echo "==> building engine (+ mainui menu)"
( cd "$WORK/engine" && ./waf configure --enable-bundled-deps --sdl2="$SDL_DIR" --enable-stbtt && ./waf build -j"$(sysctl -n hw.ncpu)" )

echo "==> building game libraries"
( cd "$WORK/client" && ./waf configure --disable-werror && ./waf build -j"$(sysctl -n hw.ncpu)" )

# --- assemble app bundle ---------------------------------------------------
APP="$OUT/Cry of Fear.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$WORK/engine/build/game_launch/cryoffear"        "$APP/Contents/MacOS/xash3d"
cp "$WORK/engine/build/engine/libxash.dylib"         "$APP/Contents/MacOS/"
cp "$WORK/engine/build/ref/gl/libref_gl.dylib"       "$APP/Contents/MacOS/"
cp "$WORK/engine/build/filesystem/filesystem_stdio.dylib" "$APP/Contents/MacOS/"
cp "$WORK/engine/build/3rdparty/mainui/libmenu.dylib"     "$APP/Contents/MacOS/"
cp -R "$SDL_DIR"                                     "$APP/Contents/MacOS/SDL2.framework"

mkdir -p "$APP/Contents/Resources/cryoffear/cl_dlls"
cp "$WORK/client/build/cl_dll/client_arm64.dylib" "$APP/Contents/Resources/cryoffear/cl_dlls/client_arm64.dylib"
cp "$WORK/client/build/dlls/hl_arm64.dylib"       "$APP/Contents/Resources/cryoffear/cl_dlls/hl_arm64.dylib"
cp "$APP/Contents/Resources/cryoffear/cl_dlls/client_arm64.dylib" "$APP/Contents/Resources/cryoffear/cl_dlls/client.dylib"
cp "$APP/Contents/Resources/cryoffear/cl_dlls/hl_arm64.dylib"     "$APP/Contents/Resources/cryoffear/cl_dlls/hl.dylib"

if [ -n "$GAME_DIR" ]; then
	echo "==> copying game data from $GAME_DIR"
	[ -d "$GAME_DIR/cryoffear" ] || { echo "no cryoffear/ inside $GAME_DIR" >&2; exit 1; }
	cp -R "$GAME_DIR/cryoffear/." "$APP/Contents/Resources/cryoffear/"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>xash3d</string>
<key>CFBundleIdentifier</key><string>local.xash.cryoffear</string>
<key>CFBundleName</key><string>Cry of Fear</string>
<key>CFBundleDisplayName</key><string>Cry of Fear</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>NSHighResolutionCapable</key><false/>
<key>LSMinimumSystemVersion</key><string>11.0</string>
<key>LSEnvironment</key><dict>
  <key>XASH3D_BASEDIR</key><string>$APP/Contents/Resources</string>
</dict>
</dict></plist>
PLIST

echo "==> signing (ad-hoc)"
find "$APP/Contents/MacOS" -name '*.dylib' -type f -exec codesign -f -s - {} \;
codesign -f -s - "$APP/Contents/MacOS/xash3d"
codesign -f -s - --deep "$APP"

echo
echo "done: $APP"
if [ -z "$GAME_DIR" ]; then
	echo "game data not included. copy your cryoffear/ into:"
	echo "  $APP/Contents/Resources/cryoffear/"
fi
