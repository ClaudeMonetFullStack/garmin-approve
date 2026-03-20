#!/usr/bin/env bash
# Claude Code PermissionRequest hook — sends permission requests to the
# Garmin Approve server and long-polls for a decision from the watch.
#
# On ANY failure (server down, timeout, bad response), outputs empty JSON
# so Claude Code falls back to the normal terminal prompt.

set -euo pipefail

# Empty object = no decision = fall back to terminal prompt
FALLBACK='{}'

# Load config — resolve symlink, then find .env next to the real script
REAL_SCRIPT="$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || readlink "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "$(dirname "$REAL_SCRIPT")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
if [[ -f "$REPO_DIR/.env" ]]; then
    set -a
    # shellcheck source=/dev/null
    source "$REPO_DIR/.env"
    set +a
fi

SERVER="${GARMIN_APPROVE_SERVER:-http://localhost:${GARMIN_APPROVE_PORT:-8765}}"
API_KEY="${GARMIN_APPROVE_API_KEY:-}"

if [[ -z "$API_KEY" ]]; then
    echo "$FALLBACK"
    exit 0
fi

# Cleanup function — cancel the server-side request on exit so the watch
# doesn't keep showing a stale prompt that was already handled locally.
REQUEST_ID=""
cleanup() {
    if [[ -n "$REQUEST_ID" ]]; then
        curl -sf --max-time 2 -X DELETE \
            "$SERVER/request/$REQUEST_ID" \
            -H "X-API-Key: $API_KEY" 2>/dev/null || true
    fi
}
trap cleanup EXIT

# Read hook input from stdin
INPUT=$(cat)

TOOL_NAME=$(echo "$INPUT" | jq -r '.tool_name // empty' 2>/dev/null || true)
if [[ -z "$TOOL_NAME" ]]; then
    echo "$FALLBACK"
    exit 0
fi

# POST /request — register the permission request
RESPONSE=$(curl -sf --max-time 5 \
    -X POST "$SERVER/request" \
    -H "Content-Type: application/json" \
    -H "X-API-Key: $API_KEY" \
    -d "$INPUT" 2>/dev/null) || {
    echo "$FALLBACK"
    exit 0
}

REQUEST_ID=$(echo "$RESPONSE" | jq -r '.request_id // empty' 2>/dev/null || true)
if [[ -z "$REQUEST_ID" ]]; then
    echo "$FALLBACK"
    exit 0
fi

# GET /decision/{id} — long-poll for watch decision (up to 90s)
DECISION_RESPONSE=$(curl -sf --max-time 95 \
    "$SERVER/decision/$REQUEST_ID?timeout=90" \
    -H "X-API-Key: $API_KEY" 2>/dev/null) || {
    echo "$FALLBACK"
    exit 0
}

DECISION=$(echo "$DECISION_RESPONSE" | jq -r '.decision // empty' 2>/dev/null || true)

case "$DECISION" in
    allow)
        cat <<'JSON'
{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}
JSON
        ;;
    deny)
        cat <<'JSON'
{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny"}}}
JSON
        ;;
    *)
        # timeout or unknown → fall back to terminal prompt
        echo "$FALLBACK"
        ;;
esac
