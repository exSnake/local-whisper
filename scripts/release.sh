#!/bin/bash
# Builds dist/Sottovoce.app and dist/Sottovoce-<version>.dmg.
#
# Usage: scripts/release.sh [version]
#
# Environment:
#   SIGN_IDENTITY    codesign identity (name or SHA-1). Defaults to "-", an ad hoc
#                    signature that Gatekeeper accepts only on the building Mac.
#   NOTARY_PROFILE   notarytool keychain profile. When set, the app and the DMG are
#                    notarized and stapled. Requires a Developer ID SIGN_IDENTITY.
#   NOTARY_KEYCHAIN  keychain holding NOTARY_PROFILE, when it is not in the search list.
set -euo pipefail

readonly VERSION="${1:-1.0.0}"
readonly APP_NAME="Sottovoce"
readonly BUNDLE_ID="com.exsnake.sottovoce"
readonly SIGN_IDENTITY="${SIGN_IDENTITY:--}"
readonly NOTARY_PROFILE="${NOTARY_PROFILE:-}"
readonly NOTARY_KEYCHAIN="${NOTARY_KEYCHAIN:-}"

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly PROJECT_DIR
readonly ENTITLEMENTS="$PROJECT_DIR/Sottovoce/Sottovoce.entitlements"
readonly DIST_DIR="$PROJECT_DIR/dist"
readonly APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
readonly DMG_PATH="$DIST_DIR/$APP_NAME-$VERSION.dmg"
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

check_configuration() {
    if notarizing && is_ad_hoc; then
        fail "NOTARY_PROFILE needs a Developer ID SIGN_IDENTITY"
    fi
    [[ -f "$ENTITLEMENTS" ]] || fail "missing $ENTITLEMENTS"
}

build_binary() {
    step "Building $APP_NAME $VERSION"
    (cd "$PROJECT_DIR" && swift build -c release)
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
    mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
    cp "$bin_dir/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/"
    cp "$PROJECT_DIR/Sottovoce/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/"
    write_info_plist "$APP_BUNDLE/Contents/Info.plist"
    printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"
}

nested_code_deepest_first() {
    find "$APP_BUNDLE/Contents" -mindepth 1 \
        \( -name '*.framework' -o -name '*.dylib' -o -name '*.bundle' -o -name '*.xpc' -o -name '*.app' \) \
        -print | awk '{ print length, $0 }' | sort -rn | cut -d' ' -f2-
}

# Signed inside out because a container's seal covers the signatures of what it holds.
sign_app() {
    step "Signing $APP_NAME.app with identity $SIGN_IDENTITY"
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
    print_summary
}

main
