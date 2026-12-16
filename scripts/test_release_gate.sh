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

# The stub answers like gh api. For a release by tag, MOCK_GH=missing is a 404, error a failed
# request, and any other value the asset names, comma separated. For the release list,
# MOCK_LIST=error is a failed request and any other value the JSON list, filtered by --jq;
# a list call without --paginate fails.
cat > "$WORK/bin/gh" <<'EOF'
#!/bin/bash
filter="" paginate=false endpoint=""
while (( $# > 0 )); do
    case "$1" in
        --jq) filter="$2"; shift ;;
        --paginate) paginate=true ;;
        api) ;;
        *) endpoint="$1" ;;
    esac
    shift
done
if [[ "$endpoint" == */releases/tags/* ]]; then
    case "$MOCK_GH" in
        missing) echo '{"message":"Not Found","status":"404"}'; echo 'gh: Not Found (HTTP 404)' >&2; exit 1 ;;
        error) echo 'error connecting to api.github.com' >&2; exit 1 ;;
        *) tr ',' '\n' <<< "$MOCK_GH" | sed '/^$/d' ;;
    esac
elif [[ "$endpoint" == */releases ]]; then
    [[ "$paginate" == true ]] || { echo 'list call without --paginate' >&2; exit 1; }
    case "$MOCK_LIST" in
        error) echo 'gh: Server Error (HTTP 502)' >&2; exit 1 ;;
        *) jq -r "$filter" <<< "$MOCK_LIST" ;;
    esac
else
    echo "unexpected endpoint $endpoint" >&2; exit 1
fi
EOF
chmod +x "$WORK/bin/gh"

failures=0

# expect <name> <secrets set> <mock gh> <expected exit> <expected output> <expected message> [mock list]
expect() {
    local name="$1" secrets="$2" mock="$3" want_exit="$4" want_output="$5" want_message="$6" list="${7:-[]}"
    local output="$WORK/output" log="$WORK/log" status=0
    : > "$output"
    PATH="$WORK/bin:$PATH" MOCK_GH="$mock" MOCK_LIST="$list" SIGNING_SECRETS_SET="$secrets" GITHUB_OUTPUT="$output" \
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

# draft <tag> <asset names, comma separated> prints one release of the list as JSON.
draft() {
    jq -cn --arg tag "$1" --arg assets "$2" \
        '{draft: true, tag_name: $tag, assets: [$assets | split(",")[] | select(. != "") | {name: .}]}'
}
OTHER_DRAFTS="[$(draft v1.1.0 Sottovoce-1.1.0.dmg,appcast.xml),$(draft v1.3.0 appcast.xml)]"

expect "draft, only the appcast" true "missing" 1 "" "Draft release v1.2.0 has appcast.xml but no Sottovoce-1.2.0.dmg" "[$(draft v1.2.0 appcast.xml)]"
expect "draft, only the DMG" true "missing" 1 "" "Draft release v1.2.0 has Sottovoce-1.2.0.dmg but no appcast.xml" "[$(draft v1.2.0 Sottovoce-1.2.0.dmg)]"
expect "draft, both" true "missing" 0 "enabled=false" "Draft release v1.2.0 already has Sottovoce-1.2.0.dmg and appcast.xml" "[$(draft v1.2.0 Sottovoce-1.2.0.dmg,appcast.xml)]"
expect "draft, empty" true "missing" 0 "enabled=true" "Draft release v1.2.0 holds neither" "[$(draft v1.2.0 '')]"
expect "two drafts for the tag" true "missing" 1 "" "2 releases carry tag v1.2.0" "[$(draft v1.2.0 ''),$(draft v1.2.0 appcast.xml)]"
expect "draft list fails" true "missing" 1 "" "the lookup failed" "error"
expect "drafts for other tags only" true "missing" 0 "enabled=true" "Release v1.2.0 holds neither" "$OTHER_DRAFTS"

# check_dist <name> <expected exit> <dmg bytes or "none"> <appcast length or "none"> <appcast DMG name>
check_dist() {
    local name="$1" want_exit="$2" bytes="$3" length="$4" offered="$5"
    local dir="$WORK/dist-$RANDOM" status=0
    mkdir -p "$dir"
    case "$bytes" in
        none) ;;
        0) : > "$dir/Sottovoce-1.2.0.dmg" ;;
        *) head -c "$bytes" /dev/zero > "$dir/Sottovoce-1.2.0.dmg" ;;
    esac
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
check_dist "dist DMG empty" 1 0 0 Sottovoce-1.2.0.dmg

if (( failures > 0 )); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
