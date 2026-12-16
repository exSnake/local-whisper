#!/bin/bash
# Builds dist/Sottovoce.app and dist/Sottovoce-<version>.dmg, and with a Developer ID
# signature dist/appcast.xml, the Sparkle feed that offers that DMG as the update.
#
# Usage: scripts/release.sh [version]
#
# The app embeds Sparkle.framework with its XPC services, signed part by part as
# Sparkle documents. The feed URL never changes: each release uploads appcast.xml next
# to the DMG and the app reads it from the latest release.
#
# Environment:
#   SIGN_IDENTITY             codesign identity (name or SHA-1). Defaults to "-", an ad
#                             hoc signature that Gatekeeper accepts only on the building
#                             Mac, with no appcast.
#   NOTARY_PROFILE            notarytool keychain profile. When set, the app and the DMG
#                             are notarized and stapled. Requires a Developer ID
#                             SIGN_IDENTITY.
#   NOTARY_KEYCHAIN           keychain holding NOTARY_PROFILE, when it is not in the
#                             search list.
#   SPARKLE_PUBLIC_KEY        EdDSA public key written to Info.plist as SUPublicEDKey.
#                             Defaults to the key on the SPARKLE_PUBLIC_KEY line below.
#                             Required with a Developer ID SIGN_IDENTITY; set it empty
#                             for an ad hoc build with no updater.
#   SPARKLE_PRIVATE_KEY       EdDSA private key that signs the DMG in the appcast, passed
#                             to generate_appcast on standard input.
#   SPARKLE_PRIVATE_KEY_FILE  file holding that private key, when SPARKLE_PRIVATE_KEY is
#                             unset. Without either, generate_appcast reads the key from
#                             the login Keychain.
set -euo pipefail

readonly VERSION="${1:-1.0.0}"
readonly APP_NAME="Sottovoce"
readonly BUNDLE_ID="com.exsnake.sottovoce"
readonly SIGN_IDENTITY="${SIGN_IDENTITY:--}"
readonly NOTARY_PROFILE="${NOTARY_PROFILE:-}"
readonly NOTARY_KEYCHAIN="${NOTARY_KEYCHAIN:-}"
readonly SPARKLE_PUBLIC_KEY="${SPARKLE_PUBLIC_KEY-OUyeE6vDKeUEthdffuWn2g4sSBFyrCceD2HhJWDn9Yg=}"
readonly SPARKLE_PRIVATE_KEY_FILE="${SPARKLE_PRIVATE_KEY_FILE:-}"
readonly REPOSITORY_URL="https://github.com/exSnake/sottovoce"
readonly FEED_URL="$REPOSITORY_URL/releases/latest/download/appcast.xml"
readonly DOWNLOAD_URL_PREFIX="$REPOSITORY_URL/releases/download/v$VERSION/"
readonly RELEASE_NOTES_URL="$REPOSITORY_URL/releases/tag/v$VERSION"

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly PROJECT_DIR
readonly ENTITLEMENTS="$PROJECT_DIR/Sottovoce/Sottovoce.entitlements"
readonly DIST_DIR="$PROJECT_DIR/dist"
readonly APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
readonly DMG_PATH="$DIST_DIR/$APP_NAME-$VERSION.dmg"
readonly APPCAST_PATH="$DIST_DIR/appcast.xml"
readonly SPARKLE_NAMESPACE="http://www.andymatuschak.org/xml-namespaces/sparkle"
readonly SPARKLE_BIN="$PROJECT_DIR/.build/artifacts/sparkle/Sparkle/bin"
readonly SPARKLE_FRAMEWORK="$APP_BUNDLE/Contents/Frameworks/Sparkle.framework"
WORK_DIR="$(mktemp -d)"
readonly WORK_DIR
trap 'rm -rf "$WORK_DIR"' EXIT

if [[ "$SIGN_IDENTITY" == "-" ]]; then
    CODESIGN_OPTIONS=(--force --sign -)
else
    CODESIGN_OPTIONS=(--force --sign "$SIGN_IDENTITY" --options runtime --timestamp)
fi
if [[ -n "$NOTARY_KEYCHAIN" ]]; then
    NOTARY_AUTH=(--keychain-profile "$NOTARY_PROFILE" --keychain "$NOTARY_KEYCHAIN")
else
    NOTARY_AUTH=(--keychain-profile "$NOTARY_PROFILE")
fi

step() { printf '\n==> %s\n' "$*"; }
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }
is_ad_hoc() { [[ "$SIGN_IDENTITY" == "-" ]]; }
notarizing() { [[ -n "$NOTARY_PROFILE" ]]; }
has_updater() { [[ -n "$SPARKLE_PUBLIC_KEY" ]]; }

check_configuration() {
    if notarizing && is_ad_hoc; then
        fail "NOTARY_PROFILE needs a Developer ID SIGN_IDENTITY"
    fi
    if ! is_ad_hoc && ! has_updater; then
        fail "a Developer ID build needs SPARKLE_PUBLIC_KEY, the EdDSA public key of the update feed"
    fi
    if [[ -n "$SPARKLE_PRIVATE_KEY_FILE" && ! -f "$SPARKLE_PRIVATE_KEY_FILE" ]]; then
        fail "SPARKLE_PRIVATE_KEY_FILE names no file"
    fi
    [[ -f "$ENTITLEMENTS" ]] || fail "missing $ENTITLEMENTS"
}

build_binary() {
    step "Building $APP_NAME $VERSION"
    (cd "$PROJECT_DIR" && swift build -c release)
}

updater_plist_keys() {
    has_updater || return 0
    cat <<EOF
    <key>SUFeedURL</key>
    <string>$FEED_URL</string>
    <key>SUPublicEDKey</key>
    <string>$SPARKLE_PUBLIC_KEY</string>
    <key>SUEnableAutomaticChecks</key>
    <true/>
    <key>SUAllowsAutomaticUpdates</key>
    <false/>
EOF
}

write_info_plist() {
    cat > "$1" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSMicrophoneUsageDescription</key>
    <string>Sottovoce needs microphone access to record audio for voice-to-text transcription.</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
    <key>NSHighResolutionCapable</key>
    <true/>
$(updater_plist_keys)
</dict>
</plist>
EOF
    plutil -lint "$1" >/dev/null
}

assemble_bundle() {
    step "Assembling $APP_BUNDLE"
    local bin_dir
    bin_dir="$(cd "$PROJECT_DIR" && swift build -c release --show-bin-path)"
    rm -rf "$DIST_DIR"
    mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources" "$APP_BUNDLE/Contents/Frameworks"
    cp "$bin_dir/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/"
    [[ -d "$bin_dir/Sparkle.framework" ]] || fail "missing $bin_dir/Sparkle.framework"
    ditto "$bin_dir/Sparkle.framework" "$SPARKLE_FRAMEWORK"
    cp "$PROJECT_DIR/Sottovoce/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/"
    write_info_plist "$APP_BUNDLE/Contents/Info.plist"
    printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"
}

# Nested code outside Sparkle.framework, which sign_sparkle covers.
nested_code_deepest_first() {
    find "$APP_BUNDLE/Contents" -mindepth 1 -path "$SPARKLE_FRAMEWORK" -prune -o \
        \( -name '*.framework' -o -name '*.dylib' -o -name '*.bundle' -o -name '*.xpc' -o -name '*.app' \) \
        -print | awk '{ print length, $0 }' | sort -rn | cut -d' ' -f2-
}

# Signs Sparkle in the order and with the options its documentation gives outside Xcode.
sign_sparkle() {
    local version="$SPARKLE_FRAMEWORK/Versions/B"
    echo "Signing nested code: Contents/Frameworks/Sparkle.framework, part by part"
    codesign "${CODESIGN_OPTIONS[@]}" "$version/XPCServices/Installer.xpc"
    codesign "${CODESIGN_OPTIONS[@]}" --preserve-metadata=entitlements "$version/XPCServices/Downloader.xpc"
    codesign "${CODESIGN_OPTIONS[@]}" "$version/Autoupdate"
    codesign "${CODESIGN_OPTIONS[@]}" "$version/Updater.app"
    codesign "${CODESIGN_OPTIONS[@]}" "$SPARKLE_FRAMEWORK"
}

# Signed inside out because a container's seal covers the signatures of what it holds.
sign_app() {
    step "Signing $APP_NAME.app with identity $SIGN_IDENTITY"
    sign_sparkle
    local nested
    while IFS= read -r nested; do
        echo "Signing nested code: ${nested#"$APP_BUNDLE/"}"
        codesign "${CODESIGN_OPTIONS[@]}" "$nested"
    done < <(nested_code_deepest_first)
    codesign "${CODESIGN_OPTIONS[@]}" --entitlements "$ENTITLEMENTS" "$APP_BUNDLE"
    codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
}

# notarytool can exit 0 on a rejected submission, so the status field decides.
notarize() {
    local file="$1"
    local name result submission_id status
    name="$(basename "$file")"
    result="$WORK_DIR/notary-$name.json"

    step "Notarizing $name"
    xcrun notarytool submit "$file" "${NOTARY_AUTH[@]}" --wait --output-format json > "$result" || true
    cat "$result"
    echo
    submission_id="$(plutil -extract id raw -o - "$result" 2>/dev/null || true)"
    status="$(plutil -extract status raw -o - "$result" 2>/dev/null || true)"
    if [[ "$status" != "Accepted" ]]; then
        if [[ -n "$submission_id" ]]; then
            xcrun notarytool log "$submission_id" "${NOTARY_AUTH[@]}" || true
        fi
        fail "notarization of $name ended with status '${status:-unknown}'"
    fi
}

staple() {
    xcrun stapler staple "$1"
    xcrun stapler validate "$1"
}

notarize_and_staple_app() {
    local zip="$WORK_DIR/$APP_NAME.zip"
    ditto -c -k --keepParent "$APP_BUNDLE" "$zip"
    notarize "$zip"
    staple "$APP_BUNDLE"
}

create_dmg() {
    step "Creating $(basename "$DMG_PATH")"
    local staging="$WORK_DIR/dmg"
    mkdir -p "$staging"
    ditto "$APP_BUNDLE" "$staging/$APP_NAME.app"
    ln -s /Applications "$staging/Applications"
    hdiutil create -volname "$APP_NAME" -srcfolder "$staging" -ov -format UDZO "$DMG_PATH"
    if ! is_ad_hoc; then
        codesign --force --sign "$SIGN_IDENTITY" --timestamp "$DMG_PATH"
        codesign --verify --strict --verbose=2 "$DMG_PATH"
    fi
}

# Runs generate_appcast with the private key from SPARKLE_PRIVATE_KEY, SPARKLE_PRIVATE_KEY_FILE
# or the login Keychain. Tracing is off inside the subshell, so the key never reaches a log.
run_generate_appcast() (
    set +x
    if [[ -n "${SPARKLE_PRIVATE_KEY:-}" ]]; then
        printf '%s' "$SPARKLE_PRIVATE_KEY" | "$SPARKLE_BIN/generate_appcast" --ed-key-file - "$@"
    elif [[ -n "$SPARKLE_PRIVATE_KEY_FILE" ]]; then
        "$SPARKLE_BIN/generate_appcast" --ed-key-file "$SPARKLE_PRIVATE_KEY_FILE" "$@"
    else
        "$SPARKLE_BIN/generate_appcast" "$@"
    fi
)

# Writes the appcast for the final DMG, signed with the EdDSA private key.
generate_appcast() {
    step "Writing $(basename "$APPCAST_PATH")"
    local archives="$WORK_DIR/appcast"
    mkdir -p "$archives"
    cp "$DMG_PATH" "$archives/"
    run_generate_appcast \
        --download-url-prefix "$DOWNLOAD_URL_PREFIX" \
        --full-release-notes-url "$RELEASE_NOTES_URL" \
        --maximum-deltas 0 \
        -o "$APPCAST_PATH" \
        "$archives"
    validate_appcast "$APPCAST_PATH"
}

appcast_value() {
    xmllint --xpath "$2" "$1" 2>/dev/null || true
}

sparkle_name() {
    printf 'local-name()="%s" and namespace-uri()="%s"' "$1" "$SPARKLE_NAMESPACE"
}

# The SUPublicEDKey the app in the DMG carries, read from the bundle the DMG was made from.
bundled_public_key() {
    plutil -extract SUPublicEDKey raw -o - "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || true
}

# Fails unless the appcast is well-formed and offers exactly this version's DMG, which is not
# empty, with its length and an EdDSA signature that the app's public key verifies over the DMG's bytes.
validate_appcast() {
    local appcast="$1"
    local name items url length size signature public_key version
    name="$(basename "$appcast")"
    xmllint --noout "$appcast" || fail "$name is not well-formed XML"
    items="$(appcast_value "$appcast" 'count(/rss/channel/item)')"
    [[ "$items" == "1" ]] || fail "$name has ${items:-no} items, expected 1"
    url="$(appcast_value "$appcast" 'string(/rss/channel/item/enclosure/@url)')"
    [[ "$url" == "$DOWNLOAD_URL_PREFIX$(basename "$DMG_PATH")" ]] || fail "$name enclosure URL is '$url'"
    length="$(appcast_value "$appcast" 'string(/rss/channel/item/enclosure/@length)')"
    size="$(stat -f %z "$DMG_PATH")"
    (( size > 0 )) || fail "$(basename "$DMG_PATH") is empty"
    [[ "$length" == "$size" ]] || fail "$name enclosure length is '$length', the DMG has $size bytes"
    signature="$(appcast_value "$appcast" "string(/rss/channel/item/enclosure/@*[$(sparkle_name edSignature)])")"
    [[ -n "$signature" ]] || fail "$name enclosure has no sparkle:edSignature"
    public_key="$(bundled_public_key)"
    [[ -n "$public_key" ]] || fail "$APP_NAME.app has no SUPublicEDKey to verify $name with"
    swift "$PROJECT_DIR/scripts/verify_ed_signature.swift" "$public_key" "$signature" "$DMG_PATH" \
        || fail "$name sparkle:edSignature does not verify over $(basename "$DMG_PATH") with SUPublicEDKey"
    version="$(appcast_value "$appcast" "string(/rss/channel/item/*[$(sparkle_name version)])")"
    [[ "$version" == "$VERSION" ]] || fail "$name sparkle:version is '$version', expected $VERSION"
    echo "$name: one item, $url, $length bytes, EdDSA signature verified, version $version"
}

verify_gatekeeper() {
    step "Gatekeeper verdicts"
    spctl -a -t open --context context:primary-signature -v "$DMG_PATH"
    spctl -a -vv "$APP_BUNDLE"
    xcrun stapler validate "$DMG_PATH"
    xcrun stapler validate "$APP_BUNDLE"
    codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
}

print_summary() {
    local mode="ad hoc signature"
    if notarizing; then
        mode="Developer ID, notarized and stapled"
    elif ! is_ad_hoc; then
        mode="Developer ID, not notarized"
    fi
    step "Done: $mode"
    echo "App: $APP_BUNDLE ($(du -sh "$APP_BUNDLE" | cut -f1))"
    echo "DMG: $DMG_PATH ($(du -sh "$DMG_PATH" | cut -f1))"
    if [[ -f "$APPCAST_PATH" ]]; then
        echo "Appcast: $APPCAST_PATH"
    else
        echo "Appcast: skipped, an ad hoc build has no EdDSA private key to sign the update"
    fi
    if has_updater; then
        echo "Updater: reads $FEED_URL"
    else
        echo "Updater: none, SPARKLE_PUBLIC_KEY is empty"
    fi
}

main() {
    check_configuration
    build_binary
    assemble_bundle
    sign_app
    if notarizing; then
        notarize_and_staple_app
    fi
    create_dmg
    if notarizing; then
        notarize "$DMG_PATH"
        staple "$DMG_PATH"
        verify_gatekeeper
    fi
    if ! is_ad_hoc; then
        generate_appcast
    fi
    print_summary
}

# Sourcing the script defines its functions for tests without building anything.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main
fi
