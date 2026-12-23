#!/bin/bash
# Checks and builds a release, then opens GitHub's new release page with the
# tag, title and notes filled in. Drag in the two zips and publish it there.
#
#   Scripts/release.sh 1.2.0      (or: make release V=1.2.0)
#
# Run it after the version's tag is pushed, see RELEASING.md.
set -euo pipefail

cd "$(dirname "$0")/.."

fail() { echo "Not ready to release: $*" >&2; exit 1; }

V="${1:-}"
[ -n "$V" ] || fail "no version given, e.g. make release V=1.2.0"

APP="build/Resizer.app"
NEW_RELEASE="https://github.com/josephscott/resizer/releases/new"

# The build must come from exactly what the tag points at, here and on GitHub.
[ -z "$(git status --porcelain)" ] || fail "there are uncommitted changes"
[ "$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)" = "$V" ] \
    || fail "Resources/Info.plist is not at version $V"
TAG="$(git rev-parse -q --verify "refs/tags/$V")" || fail "there is no tag $V"
[ "$(git rev-parse "$TAG^{commit}")" = "$(git rev-parse HEAD)" ] \
    || fail "tag $V is not the commit checked out"
[ "$(git ls-remote origin "refs/tags/$V" | cut -f 1)" = "$TAG" ] \
    || fail "tag $V is not on GitHub, run git push origin trunk $V"

make zip verify

# An ad-hoc signature changes with every build, so everyone would have to
# grant Accessibility access again.
SIGNATURE="$(codesign -dvv "$APP" 2>&1)"
case "$SIGNATURE" in
    *Authority=*) ;;
    *) fail "the app is ad-hoc signed, rebuild it with your certificate: make -B app" ;;
esac

NOTES="$(make -s notes V="$V")"

urlencode() { printf '%s' "$1" | perl -0777 -pe 's/([^A-Za-z0-9._~-])/sprintf("%%%02X", ord($1))/seg'; }

open "$NEW_RELEASE?tag=$(urlencode "$V")&title=$(urlencode "Resizer $V")&body=$(urlencode "$NOTES")"
open build

echo
echo "Resizer $V is ready. In the browser, drag in both files and publish:"
echo "  build/Resizer.zip"
echo "  build/Resizer.dSYM.zip"
