#!/usr/bin/env bash
# .claude/hooks/session-start.sh — Prints concise environment state and clears stale retry counters.
set -euo pipefail

BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'no-git')"
DIRTY_COUNT="$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')"

# Clear any stale retry counter for this session if session_id is passed on stdin
PAYLOAD="$(cat 2>/dev/null || true)"
SESSION_ID="$(printf '%s' "$PAYLOAD" | jq -r '.session_id // "default"' 2>/dev/null || echo 'default')"
rm -f "/tmp/factory-stop-retries-${SESSION_ID}"

echo "[factory-session] branch=${BRANCH} dirty_files=${DIRTY_COUNT}"
