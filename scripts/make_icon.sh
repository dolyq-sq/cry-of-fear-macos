#!/bin/bash
# make_icon.sh <logo.jpg> <App.app> — turn a square image into the app icon
set -euo pipefail
SRC="${1:?usage: make_icon.sh logo.jpg App.app}"
APP="${2:?usage: make_icon.sh logo.jpg App.app}"
TMP="$(mktemp -d)"
SET="$TMP/icon.iconset"
mkdir -p "$SET"

for s in 16 32 128 256 512; do
  sips -s format png -z "$s" "$s" "$SRC" --out "$SET/icon_${s}x${s}.png" >/dev/null
  sips -s format png -z $((s*2)) $((s*2)) "$SRC" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done

iconutil -c icns "$SET" -o "$APP/Contents/Resources/icon.icns"
/usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string icon.icns" "$APP/Contents/Info.plist" 2>/dev/null || \
/usr/libexec/PlistBuddy -c "Set :CFBundleIconFile icon.icns" "$APP/Contents/Info.plist"
codesign -f -s - --deep "$APP"
echo "icon applied to $APP"
rm -rf "$TMP"
