#!/bin/bash
# Publishes the files that Scripts/release.sh uploaded. Runs on GitHub, from
# .github/workflows/release.yml, on a checkout of the upload branch.
#
# Needs GITHUB_TOKEN, GITHUB_REPOSITORY and GITHUB_REF_NAME.
set -euo pipefail

fail() { echo "::error::$*"; exit 1; }

V="${GITHUB_REF_NAME#release-upload/}"
[ "$V" != "$GITHUB_REF_NAME" ] || fail "$GITHUB_REF_NAME is not an upload branch"

# The upload must be the tagged commit plus the release/ folder, nothing else.
git fetch --quiet --depth=1 origin "+refs/tags/$V:refs/tags/$V" || fail "there is no tag $V"
[ "$(git rev-parse HEAD^)" = "$(git rev-parse "refs/tags/$V^{commit}")" ] \
    || fail "the upload is not based on tag $V"
[ -z "$(git diff --name-only HEAD^ HEAD -- ':(exclude)release')" ] \
    || fail "the upload changes files outside release/"
(cd release && shasum -a 256 -c SHA256SUMS) || fail "a file does not match its SHA-256"

api() { # api METHOD URL [curl options]
    local method="$1" url="$2"; shift 2
    curl -fsS -X "$method" "$url" \
        -H "Authorization: Bearer $GITHUB_TOKEN" \
        -H "Accept: application/vnd.github+json" \
        -H "X-GitHub-Api-Version: 2022-11-28" "$@"
}
API="https://api.github.com/repos/$GITHUB_REPOSITORY"
UPLOADS="https://uploads.github.com/repos/$GITHUB_REPOSITORY"

if api GET "$API/releases/tags/$V" >/dev/null 2>&1; then
    fail "release $V already exists"
fi

# Start as a draft, so a failed upload is never public.
ID="$(jq -n --arg v "$V" --rawfile notes release/notes.md \
        '{tag_name: $v, name: "Resizer \($v)", body: $notes, draft: true}' \
    | api POST "$API/releases" --data-binary @- | jq -er .id)"
trap 'api DELETE "$API/releases/$ID" || true' EXIT

for f in Resizer.zip Resizer.dSYM.zip; do
    api POST "$UPLOADS/releases/$ID/assets?name=$f" \
        -H "Content-Type: application/zip" --data-binary "@release/$f" >/dev/null
done

if [ ! -f release/draft ]; then
    api PATCH "$API/releases/$ID" --data-binary '{"draft": false, "make_latest": "true"}' >/dev/null
fi
trap - EXIT

# Last: release.sh waits for the branch to go away.
api DELETE "$API/git/refs/heads/$GITHUB_REF_NAME"
echo "Release $V is done"
