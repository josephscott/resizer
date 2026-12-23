#!/bin/bash
# Publishes a GitHub release with the app, its debug symbols and the notes.
#
#   Scripts/release.sh 1.2.0      (or: make release V=1.2.0)
#
# Run it after the version's tag is pushed, see RELEASING.md. Every check runs
# before anything is published.
set -euo pipefail

cd "$(dirname "$0")/.."

fail() { echo "Not released: $*" >&2; exit 1; }

V="${1:-}"
[ -n "$V" ] || fail "no version given, e.g. make release V=1.2.0"

APP="build/Resizer.app"

command -v gh >/dev/null || fail "the GitHub CLI is missing, see https://cli.github.com"
gh auth status >/dev/null 2>&1 || fail "not signed in to GitHub, run gh auth login"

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

# gh uploads the files to a draft first, so a failed upload is never public.
printf '%s\n' "$NOTES" | gh release create "$V" build/Resizer.zip build/Resizer.dSYM.zip \
    --verify-tag --title "Resizer $V" --notes-file -
