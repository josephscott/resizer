#!/bin/bash
# Builds build/Resizer.app from the Swift package.
#
#   Scripts/build-app.sh
#   CODESIGN_IDENTITY="My Cert" Scripts/build-app.sh
#
# Signing identity, in order of preference:
#   1. $CODESIGN_IDENTITY, if set
#   2. a certificate named "Resizer Local Signing" in your keychain
#   3. ad-hoc ("-")
#
# macOS ties the Accessibility permission to the app's code signature. With
# ad-hoc signing the signature changes on every build, so after a rebuild you
# must remove and re-add Resizer under System Settings → Privacy & Security →
# Accessibility. A certificate keeps the signature stable across rebuilds.
#
# To create the local certificate: Keychain Access → Certificate Assistant →
# Create a Certificate, name "Resizer Local Signing", Identity Type
# "Self-Signed Root", Certificate Type "Code Signing".
set -euo pipefail

cd "$(dirname "$0")/.."

LOCAL_IDENTITY="Resizer Local Signing"
APP="build/Resizer.app"

if [ -n "${CODESIGN_IDENTITY:-}" ]; then
    IDENTITY="$CODESIGN_IDENTITY"
# No -v: a self-signed certificate is not "valid" to the system trust policy,
# but codesign can still sign with it.
elif security find-identity -p codesigning 2>/dev/null | grep -q "\"$LOCAL_IDENTITY\""; then
    IDENTITY="$LOCAL_IDENTITY"
else
    IDENTITY="-"
fi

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

if [ "$IDENTITY" = "-" ]; then
    echo "Built $APP (ad-hoc signed: Accessibility access must be re-granted after each build)"
else
    echo "Built $APP (signed with \"$IDENTITY\")"
fi
