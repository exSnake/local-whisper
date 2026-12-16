#!/bin/bash
# Runs every branch of scripts/release_gate.sh against a gh stub on PATH and exits non-zero
# when one behaves otherwise than expected.
#
# Usage: scripts/test_release_gate.sh
set -euo pipefail

GATE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/release_gate.sh"
readonly GATE
WORK="$(mktemp -d)"
readonly WORK
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/bin"

# The stub answers like gh api: MOCK_GH=missing is a 404, error a failed request, and any
# other value the asset names, comma separated.
cat > "$WORK/bin/gh" <<'EOF'
#!/bin/bash
case "$MOCK_GH" in
    missing) echo '{"message":"Not Found","status":"404"}'; echo 'gh: Not Found (HTTP 404)' >&2; exit 1 ;;
    error) echo 'error connecting to api.github.com' >&2; exit 1 ;;
    *) tr ',' '\n' <<< "$MOCK_GH" | sed '/^$/d' ;;
esac
EOF
chmod +x "$WORK/bin/gh"

failures=0

# expect <name> <secrets set> <mock gh> <expected exit> <expected output> <expected message>
expect() {
    local name="$1" secrets="$2" mock="$3" want_exit="$4" want_output="$5" want_message="$6"
    local output="$WORK/output" log="$WORK/log" status=0
    : > "$output"
    PATH="$WORK/bin:$PATH" MOCK_GH="$mock" SIGNING_SECRETS_SET="$secrets" GITHUB_OUTPUT="$output" \
        TAG=v1.2.0 DMG=Sottovoce-1.2.0.dmg GITHUB_REPOSITORY=exSnake/sottovoce \
        "$GATE" decide > "$log" 2>&1 || status=$?
    if [[ "$status" == "$want_exit" && "$(cat "$output")" == "$want_output" ]] && grep -Fq "$want_message" "$log"; then
        printf 'ok    %s: exit %s, output "%s", %s\n' "$name" "$status" "$(cat "$output")" "$(grep -m1 '::' "$log" || echo 'no message')"
    else
        printf 'FAIL  %s: exit %s, output "%s"\n' "$name" "$status" "$(cat "$output")"
        sed 's/^/      /' "$log"
        failures=$((failures + 1))
    fi
}

expect "secrets missing" false "error" 0 "enabled=false" "Signing secrets not set"
expect "no release" true "missing" 0 "enabled=true" "holds neither Sottovoce-1.2.0.dmg nor appcast.xml"
expect "release, no assets" true "" 0 "enabled=true" "holds neither Sottovoce-1.2.0.dmg nor appcast.xml"
expect "release, other assets only" true "notes.txt" 0 "enabled=true" "holds neither Sottovoce-1.2.0.dmg nor appcast.xml"
expect "both present" true "Sottovoce-1.2.0.dmg,appcast.xml" 0 "enabled=false" "already has Sottovoce-1.2.0.dmg and appcast.xml"
expect "only the DMG" true "Sottovoce-1.2.0.dmg" 1 "" "has Sottovoce-1.2.0.dmg but no appcast.xml"
expect "only the appcast" true "appcast.xml" 1 "" "has appcast.xml but no Sottovoce-1.2.0.dmg"
expect "older DMG and appcast" true "Sottovoce-1.1.0.dmg,appcast.xml" 1 "" "has appcast.xml but no Sottovoce-1.2.0.dmg"
expect "lookup fails" true "error" 1 "" "the lookup failed"

# check_dist <name> <expected exit> <dmg bytes or "none"> <appcast length or "none"> <appcast DMG name>
check_dist() {
    local name="$1" want_exit="$2" bytes="$3" length="$4" offered="$5"
    local dir="$WORK/dist-$RANDOM" status=0
    mkdir -p "$dir"
    [[ "$bytes" == none ]] || head -c "$bytes" /dev/zero > "$dir/Sottovoce-1.2.0.dmg"
    [[ "$length" == none ]] || printf '<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel><item><enclosure url="https://example.com/v1.2.0/%s" length="%s"/></item></channel></rss>\n' "$offered" "$length" > "$dir/appcast.xml"
    "$GATE" check-dist "$dir/Sottovoce-1.2.0.dmg" "$dir/appcast.xml" > "$WORK/log" 2>&1 || status=$?
    if [[ "$status" == "$want_exit" ]]; then
        printf 'ok    %s: exit %s, %s\n' "$name" "$status" "$(head -1 "$WORK/log")"
    else
        printf 'FAIL  %s: exit %s\n' "$name" "$status"
        sed 's/^/      /' "$WORK/log"
        failures=$((failures + 1))
    fi
}

check_dist "dist pair matches" 0 2048 2048 Sottovoce-1.2.0.dmg
check_dist "dist DMG missing" 1 none 2048 Sottovoce-1.2.0.dmg
check_dist "dist appcast missing" 1 2048 none Sottovoce-1.2.0.dmg
check_dist "dist length differs" 1 2048 1024 Sottovoce-1.2.0.dmg
check_dist "dist names another DMG" 1 2048 2048 Sottovoce-1.1.0.dmg

if (( failures > 0 )); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
