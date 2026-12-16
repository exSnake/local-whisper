#!/bin/bash
# Release workflow gates for the update pair, the DMG and appcast.xml of one build.
#
# Usage:
#   scripts/release_gate.sh decide
#       Writes enabled=true or enabled=false to $GITHUB_OUTPUT: whether CI builds with
#       Developer ID and publishes the pair. Reads:
#         TAG                   release tag, such as v1.2.0
#         DMG                   DMG asset name, such as Sottovoce-1.2.0.dmg
#         GITHUB_REPOSITORY     owner/name
#         SIGNING_SECRETS_SET   true when every signing secret is set
#       Publishes when the secrets are set and the release holds neither file. Builds ad hoc
#       when a secret is missing or the release holds both. Fails when it holds one of the
#       two, or when the release lookup fails for a reason other than a missing release.
#
#   scripts/release_gate.sh check-dist <dmg> <appcast>
#       Fails unless both files exist and the appcast offers that DMG with its byte length.
set -euo pipefail

readonly APPCAST="appcast.xml"

notice() { printf '::notice::%s\n' "$*"; }
fail() { printf '::error::%s\n' "$*"; exit 1; }
output() { printf '%s\n' "$1" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is not set}"; }

# Sets ASSETS to the release's asset names, one per line, or to nothing when the release does
# not exist; fails on any other lookup error.
read_release_assets() {
    local errors status
    errors="$(mktemp)"
    status=0
    ASSETS="$(gh api "repos/$GITHUB_REPOSITORY/releases/tags/$TAG" --jq '.assets[].name' 2> "$errors")" || status=$?
    if (( status != 0 )); then
        if grep -q 'HTTP 404' "$errors"; then
            rm -f "$errors"
            ASSETS=""
            return 0
        fi
        cat "$errors" >&2
        rm -f "$errors"
        fail "Could not read release $TAG: the lookup failed, so CI cannot tell which assets it holds."
    fi
    rm -f "$errors"
}

has_asset() {
    grep -Fqx "$1" <<< "$2"
}

decide() {
    : "${TAG:?}" "${DMG:?}" "${GITHUB_REPOSITORY:?}"
    if [[ "${SIGNING_SECRETS_SET:-}" != "true" ]]; then
        output "enabled=false"
        notice "Signing secrets not set: building ad hoc, no release asset."
        return
    fi
    local has_dmg=false has_appcast=false
    read_release_assets
    has_asset "$DMG" "$ASSETS" && has_dmg=true
    has_asset "$APPCAST" "$ASSETS" && has_appcast=true
    case "$has_dmg/$has_appcast" in
        false/false)
            output "enabled=true"
            notice "Release $TAG holds neither $DMG nor $APPCAST: CI signs, notarizes and publishes both from this build."
            ;;
        true/true)
            output "enabled=false"
            notice "Release $TAG already has $DMG and $APPCAST: building ad hoc, the release stays as it is."
            ;;
        true/false)
            fail "Release $TAG has $DMG but no $APPCAST. Delete $DMG, or upload the $APPCAST built with it by hand, then run the workflow again."
            ;;
        false/true)
            fail "Release $TAG has $APPCAST but no $DMG. Delete $APPCAST, or upload the $DMG built with it by hand, then run the workflow again."
            ;;
    esac
}

check_dist() {
    local dmg="$1" appcast="$2"
    local url length size
    [[ -f "$dmg" ]] || fail "Missing $dmg"
    [[ -f "$appcast" ]] || fail "Missing $appcast"
    url="$(xmllint --xpath 'string(/rss/channel/item/enclosure/@url)' "$appcast" 2>/dev/null || true)"
    [[ "$url" == */"$(basename "$dmg")" ]] || fail "$appcast offers '$url', expected $(basename "$dmg")"
    length="$(xmllint --xpath 'string(/rss/channel/item/enclosure/@length)' "$appcast" 2>/dev/null || true)"
    size="$(stat -f %z "$dmg")"
    [[ "$length" == "$size" ]] || fail "$appcast gives length '$length', $dmg has $size bytes"
    echo "$(basename "$appcast") offers $(basename "$dmg"), $size bytes"
}

case "${1:-}" in
    decide) decide ;;
    check-dist) (( $# == 3 )) || fail "usage: $0 check-dist <dmg> <appcast>"; check_dist "$2" "$3" ;;
    *) fail "usage: $0 decide | check-dist <dmg> <appcast>" ;;
esac
