#!/bin/bash
# Checks Resizer's code against real windows: resizing, limits, full screen,
# frozen apps and clicking. Takes over the mouse for about 20 seconds.
#
#   Scripts/check-windows.sh          (or: make check-windows)
#
# The checks are an app of their own (Tests/WindowChecks), built from the same
# source as Resizer, because Resizer has no way for other programs to control
# it. The app needs Accessibility access once. Signing it with the Resizer
# Signing certificate keeps that access when it is rebuilt.
set -euo pipefail

cd "$(dirname "$0")/.."

NAME="Resizer Window Checks"
APP="build/$NAME.app"

IDENTITY="${CODESIGN_IDENTITY:-}"
if [ -z "$IDENTITY" ]; then
    IDENTITY="$(security find-identity -p codesigning 2>/dev/null | awk '/"Resizer Signing"/ {print $2; exit}')"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
# Everything except Resizer's own main.swift.
find Sources/Resizer -name '*.swift' ! -name main.swift -print0 \
    | xargs -0 swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos15.0" \
        -o "$APP/Contents/MacOS/checks" Tests/WindowChecks/*.swift
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>checks</string>
	<key>CFBundleIdentifier</key><string>org.josephscott.Resizer.WindowChecks</string>
	<key>CFBundleName</key><string>$NAME</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force --options runtime --sign "${IDENTITY:--}" "$APP" 2>/dev/null

echo "Checking real windows. Leave the mouse and keyboard alone for about 20 seconds."
REPORT="$(mktemp)"
trap 'rm -f "$REPORT"' EXIT
# Opened as an app so that macOS checks its access, not the terminal's.
open -n -W --stdout "$REPORT" --stderr "$REPORT" "$APP"
cat "$REPORT"

if grep -qx "no access" "$REPORT"; then
    echo "Turn on \"$NAME\" in System Settings → Privacy & Security → Accessibility, then run this again." >&2
    exit 1
fi
grep -qx "All window checks passed" "$REPORT"
