#!/bin/bash
# Checks the version rules from CLAUDE.md against the last release.
# Prints "release" when VERSION has not been released yet, "released" otherwise.
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "error: $*" >&2; exit 1; }

VERSION="$(cat VERSION)"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "VERSION must look like 1.2.3, not '$VERSION'"
[[ -n "$(scripts/release-notes.sh)" ]] || fail "CHANGELOG.md has no section '## $VERSION'"

LAST="$(git tag --list 'v[0-9]*' --sort=-v:refname | head -1)"
if [[ -z "$LAST" ]]; then echo release; exit; fi
if [[ "$LAST" == "v$VERSION" ]]; then
    git diff --quiet "$LAST" HEAD -- Sources scripts/build.sh Package.swift \
        || fail "the app changed since $LAST: raise VERSION and describe the change in CHANGELOG.md"
    echo released
    exit
fi
[[ "$(printf '%s\n' "${LAST#v}" "$VERSION" | sort -V | tail -1)" == "$VERSION" ]] \
    || fail "VERSION $VERSION is older than the released ${LAST#v}"
echo release
