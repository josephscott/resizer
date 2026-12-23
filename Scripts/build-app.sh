#!/bin/bash
# Builds build/Resizer.app, and its debug symbols in build/Resizer.dSYM, from
# the Swift package.
#
#   Scripts/build-app.sh
#   CODESIGN_IDENTITY="My Cert" Scripts/build-app.sh
#
# Signing identity, in order of preference:
#   1. $CODESIGN_IDENTITY, if set (a certificate name or SHA-1 hash)
#   2. the certificate named "Resizer Signing", which signs the releases
#   3. the code signing certificate in your keychain, if there is exactly one
#   4. ad-hoc ("-")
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
DSYM="build/Resizer.dSYM"

# Universal binary: runs natively on Apple silicon and Intel Macs.
ARCHS="--arch arm64 --arch x86_64"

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
    RELEASE="$(printf '%s' "$FOUND" | grep -F '"Resizer Signing"' || true)"
    if [ -n "$RELEASE" ]; then FOUND="$RELEASE"; fi
    COUNT="$(printf '%s' "$FOUND" | grep -c . || true)"
    if [ "$COUNT" = "1" ]; then
        # Sign by hash so a similarly named certificate can never be picked.
        IDENTITY="$(printf '%s' "$FOUND" | awk '{print $2}')"
        IDENTITY_NAME="$(printf '%s' "$FOUND" | sed -E 's/^[^"]*"([^"]*)".*$/\1/')"
    elif [ "$COUNT" != "0" ]; then
        echo "Found $COUNT code signing certificates; set CODESIGN_IDENTITY to choose one. Using ad-hoc signing." >&2
    fi
fi

swift build -c release $ARCHS

BIN="$(swift build -c release $ARCHS --show-bin-path)/Resizer"

rm -rf "$APP" "$DSYM"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Resizer"

# Ship without symbols, which are about a third of the binary. Crash reports
# then show addresses; the dSYM turns them back into function names:
#   atos -arch arm64 -o build/Resizer.dSYM/Contents/Resources/DWARF/Resizer \
#        -l <load address> <address>
# Strip before signing, since it changes the binary.
dsymutil "$BIN" -o "$DSYM"
strip "$APP/Contents/MacOS/Resizer"

cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

# The hardened runtime stops other programs from loading code into Resizer and
# using its Accessibility permission.
codesign --force --options runtime --sign "$IDENTITY" --identifier org.josephscott.Resizer "$APP"

if [ "$IDENTITY" = "-" ]; then
    echo "Built $APP (ad-hoc signed: Accessibility access must be re-granted after each build)"
else
    echo "Built $APP (signed with \"$IDENTITY_NAME\")"
fi
