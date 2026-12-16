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
#       The release is the published one for the tag or, when there is none, the one draft
#       with that tag in the release list, which the publishing step would finalize.
#       Publishes when the secrets are set and no release holds either file. Builds ad hoc
#       when a secret is missing or the release holds both; a draft holding both stays a
#       draft to publish by hand. Fails when the release holds one of the two, when more
#       than one draft carries the tag, or when either lookup fails.
#
#   scripts/release_gate.sh check-dist <dmg> <appcast>
#       Fails unless both files exist, the DMG is not empty and the appcast offers that DMG
#       with its byte length.
set -euo pipefail

readonly APPCAST="appcast.xml"

notice() { printf '::notice::%s\n' "$*"; }
fail() { printf '::error::%s\n' "$*"; exit 1; }
output() { printf '%s\n' "$1" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is not set}"; }

lookup_failed() {
    cat "$1" >&2
    rm -f "$1"
    fail "Could not read release $TAG: the lookup failed, so CI cannot tell which assets it holds."
}

# Sets ASSETS to the asset names of the published release for the tag, one per line, and
# KIND to "Release"; without one, reads the draft with that tag. Fails on any lookup error.
read_release_assets() {
    local errors status=0
    errors="$(mktemp)"
    KIND="Release"
    ASSETS="$(gh api "repos/$GITHUB_REPOSITORY/releases/tags/$TAG" --jq '.assets[].name' 2> "$errors")" || status=$?
    if (( status != 0 )); then
        grep -q 'HTTP 404' "$errors" || lookup_failed "$errors"
        rm -f "$errors"
        read_draft_assets
        return 0
    fi
    rm -f "$errors"
}

# Sets ASSETS and KIND from the drafts in the paginated release list whose tag is TAG: none
# leaves ASSETS empty, one gives its assets, more than one fails.
read_draft_assets() {
    local errors status=0 listing matches
    [[ "$TAG" =~ ^[A-Za-z0-9._+-]+$ ]] || fail "Tag $TAG has characters the draft lookup does not accept."
    errors="$(mktemp)"
    listing="$(gh api --paginate "repos/$GITHUB_REPOSITORY/releases" \
        --jq ".[] | select(.tag_name == \"$TAG\") | \"release:\(.id)\", (.assets[] | \"asset:\(.name)\")" \
        2> "$errors")" || status=$?
    (( status == 0 )) || lookup_failed "$errors"
    rm -f "$errors"
    matches="$(grep -c '^release:' <<< "$listing" || true)"
    ASSETS="$(sed -n 's/^asset://p' <<< "$listing")"
    case "$matches" in
        0) ;;
        1) KIND="Draft release" ;;
        *) fail "$matches releases carry tag $TAG: CI cannot tell which one it would publish. Delete the extra drafts, then run the workflow again." ;;
    esac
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
            notice "$KIND $TAG holds neither $DMG nor $APPCAST: CI signs, notarizes and publishes both from this build."
            ;;
        true/true)
            output "enabled=false"
            if [[ "$KIND" == "Release" ]]; then
                notice "Release $TAG already has $DMG and $APPCAST: building ad hoc, the release stays as it is."
            else
                notice "Draft release $TAG already has $DMG and $APPCAST: building ad hoc, the draft stays as it is. Publish it by hand."
            fi
            ;;
        true/false)
            fail "$KIND $TAG has $DMG but no $APPCAST. Delete $DMG, or upload the $APPCAST built with it by hand, then run the workflow again."
            ;;
        false/true)
            fail "$KIND $TAG has $APPCAST but no $DMG. Delete $APPCAST, or upload the $DMG built with it by hand, then run the workflow again."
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
    (( size > 0 )) || fail "$dmg is empty"
    [[ "$length" == "$size" ]] || fail "$appcast gives length '$length', $dmg has $size bytes"
    echo "$(basename "$appcast") offers $(basename "$dmg"), $size bytes"
}

case "${1:-}" in
    decide) decide ;;
    check-dist) (( $# == 3 )) || fail "usage: $0 check-dist <dmg> <appcast>"; check_dist "$2" "$3" ;;
    *) fail "usage: $0 decide | check-dist <dmg> <appcast>" ;;
esac
