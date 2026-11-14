#!/bin/bash
# Builds build/Resizer.app from the Swift package.
#
#   Scripts/build-app.sh
#   CODESIGN_IDENTITY="My Cert" Scripts/build-app.sh
#
# Signing identity, in order of preference:
#   1. $CODESIGN_IDENTITY, if set (a certificate name or SHA-1 hash)
#   2. the code signing certificate in your keychain, if there is exactly one
#   3. ad-hoc ("-")
#
# macOS ties the Accessibility permission to the app's code signature. With
# ad-hoc signing the signature changes on every build, so after a rebuild you
# must remove and re-add Resizer under System Settings → Privacy & Security →
# Accessibility. A certificate keeps the signature stable across rebuilds.
#
# To create a local certificate: Keychain Access → Certificate Assistant →
# Create a Certificate, Identity Type "Self-Signed Root", Certificate Type
# "Code Signing".
set -euo pipefail

cd "$(dirname "$0")/.."

APP="build/Resizer.app"

IDENTITY="-"
IDENTITY_NAME=""
if [ -n "${CODESIGN_IDENTITY:-}" ]; then
    IDENTITY="$CODESIGN_IDENTITY"
    IDENTITY_NAME="$CODESIGN_IDENTITY"
else
    # No -v: a self-signed certificate is not "valid" to the system trust
    # policy, but codesign can still sign with it. Lines look like:
    #   1) <40-hex-hash> "Certificate Name" (CSSMERR_TP_NOT_TRUSTED)
    # A trusted certificate is listed twice, hence the de-duplication by hash.
    FOUND="$(security find-identity -p codesigning 2>/dev/null \
        | grep -E '^ +[0-9]+\) [0-9A-F]{40} "' | sort -u -k2,2 || true)"
    COUNT="$(printf '%s' "$FOUND" | grep -c . || true)"
    if [ "$COUNT" = "1" ]; then
        # Sign by hash so a similarly named certificate can never be picked.
        IDENTITY="$(printf '%s' "$FOUND" | awk '{print $2}')"
        IDENTITY_NAME="$(printf '%s' "$FOUND" | sed -E 's/^[^"]*"([^"]*)".*$/\1/')"
    elif [ "$COUNT" != "0" ]; then
        echo "Found $COUNT code signing certificates; set CODESIGN_IDENTITY to choose one. Using ad-hoc signing." >&2
    fi
fi

swift build -c release

BIN="$(swift build -c release --show-bin-path)/Resizer"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Resizer"
# Drop symbol and debug tables: roughly 40% of the binary, never used at run
# time. Crash reports for this build will show addresses instead of names.
strip -rSTx "$APP/Contents/MacOS/Resizer"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

codesign --force --sign "$IDENTITY" --identifier org.josephscott.Resizer "$APP"

if [ "$IDENTITY" = "-" ]; then
    echo "Built $APP (ad-hoc signed: Accessibility access must be re-granted after each build)"
else
    echo "Built $APP (signed with \"$IDENTITY_NAME\")"
fi
