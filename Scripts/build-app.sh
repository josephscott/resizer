#!/bin/bash
# Builds build/Resizer.app from the Swift package.
#
#   Scripts/build-app.sh            # release build, ad-hoc signed
#   CODESIGN_IDENTITY="My Cert" Scripts/build-app.sh
#
# Note: macOS ties the Accessibility permission to the app's code signature.
# With ad-hoc signing ("-") the signature changes on every build, so after a
# rebuild you must remove and re-add Resizer under System Settings → Privacy &
# Security → Accessibility. Signing with a stable certificate avoids that.
set -euo pipefail

cd "$(dirname "$0")/.."

IDENTITY="${CODESIGN_IDENTITY:--}"
APP="build/Resizer.app"

swift build -c release

BIN="$(swift build -c release --show-bin-path)/Resizer"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Resizer"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

codesign --force --sign "$IDENTITY" --identifier org.josephscott.Resizer "$APP"

echo "Built $APP"
