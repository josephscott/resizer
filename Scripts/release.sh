#!/bin/bash
# Checks, builds and publishes a GitHub release.
#
#   Scripts/release.sh 1.2.0              (or: make release V=1.2.0)
#   DRAFT=1 Scripts/release.sh 1.2.0      leaves it as a draft on GitHub
#
# The app is built and signed here, so the certificate never leaves this Mac.
# The files go to GitHub as a commit on a temporary branch, release-upload/1.2.0,
# using the same git access as any push. .github/workflows/release.yml then runs
# Scripts/publish-release.sh there, which publishes them and deletes the branch.
#
# Run it after the version's tag is pushed, see RELEASING.md.
set -euo pipefail

cd "$(dirname "$0")/.."

fail() { echo "Not ready to release: $*" >&2; exit 1; }

V="${1:-}"
[ -n "$V" ] || fail "no version given, e.g. make release V=1.2.0"

APP="build/Resizer.app"
REPO_URL="https://github.com/josephscott/resizer"
UPLOAD="refs/heads/release-upload/$V"

# The build must come from exactly what the tag points at, here and on GitHub.
[ -z "$(git status --porcelain)" ] || fail "there are uncommitted changes"
[ "$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)" = "$V" ] \
    || fail "Resources/Info.plist is not at version $V"
grep -qE "^## ${V//./\\.} - [0-9]{4}-[0-9]{2}-[0-9]{2}\$" CHANGELOG.md \
    || fail "CHANGELOG.md needs a line like: ## $V - $(date +%Y-%m-%d)"
TAG="$(git rev-parse -q --verify "refs/tags/$V")" || fail "there is no tag $V"
[ "$(git rev-parse "$TAG^{commit}")" = "$(git rev-parse HEAD)" ] \
    || fail "tag $V is not the commit checked out"
[ "$(git ls-remote origin "refs/tags/$V" | cut -f 1)" = "$TAG" ] \
    || fail "tag $V is not on GitHub, run git push origin trunk $V"

make test
make check-windows
make zip verify

# macOS ties the Accessibility permission to the certificate. Signed any other
# way, everyone would have to grant access again. This is the SHA-1 of the
# Resizer Signing certificate, as macOS records it in the app's signature.
CERTIFICATE="fd75940489369282540b37246cfcca540cd01e6b"
REQUIREMENT="$(codesign -d -r- "$APP" 2>&1)"
case "$REQUIREMENT" in
    *"certificate leaf = H\"$CERTIFICATE\""*) ;;
    *) fail "the app is not signed with the Resizer Signing certificate, rebuild it: make -B app" ;;
esac

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

make -s notes V="$V" > "$WORK/notes.md"
cp build/Resizer.zip build/Resizer.dSYM.zip "$WORK/"
(cd "$WORK" && shasum -a 256 Resizer.zip Resizer.dSYM.zip > SHA256SUMS)
if [ -n "${DRAFT:-}" ]; then touch "$WORK/draft"; fi

# Commit the files in release/ on top of the tag. A separate index leaves the
# checkout and the current branch alone.
COMMIT="$(
    set -e
    export GIT_INDEX_FILE="$WORK/index"
    git read-tree HEAD
    for f in Resizer.zip Resizer.dSYM.zip SHA256SUMS notes.md draft; do
        [ -f "$WORK/$f" ] || continue
        blob="$(git hash-object -w --no-filters "$WORK/$f")"
        git update-index --add --cacheinfo "100644,$blob,release/$f"
    done
    git commit-tree "$(git write-tree)" -p HEAD -m "Files for release $V"
)"

# Forced, so a new attempt replaces the branch a failed one left behind.
git push --quiet --force origin "$COMMIT:$UPLOAD"

echo "Uploaded. Waiting for GitHub to publish it."
# The workflow deletes the branch as its last step. A failed check, such as a
# dropped connection, counts as not finished.
DONE=""
for _ in $(seq "${WAIT_TRIES:-60}"); do
    sleep "${WAIT_SECONDS:-5}"
    if LEFT="$(git ls-remote origin "$UPLOAD")" && [ -z "$LEFT" ]; then
        DONE=1
        break
    fi
done
if [ -z "$DONE" ]; then
    echo "GitHub has not finished. See what happened at $REPO_URL/actions" >&2
    exit 1
fi
git update-ref -d "refs/remotes/origin/release-upload/$V"

if [ -n "${DRAFT:-}" ]; then
    echo "The draft is ready, look for it at $REPO_URL/releases"
    exit 0
fi

curl -fsSL --retry 5 --retry-all-errors -o "$WORK/public.zip" "$REPO_URL/releases/download/$V/Resizer.zip"
cmp "$WORK/public.zip" build/Resizer.zip || {
    echo "The published Resizer.zip is not the one built here" >&2
    exit 1
}
echo "Published, and the public Resizer.zip matches: $REPO_URL/releases/tag/$V"
