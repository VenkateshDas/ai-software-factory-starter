#!/usr/bin/env bash
# .claude/hooks/stop-verify-gate.sh — Safe, recursion-proof Stop quality gate.
# - Immediately exits 0 if stop_hook_active is true (prevents infinite loops).
# - Exits 0 on Q&A or doc-only turns (no code files modified).
# - Tracks retries in /tmp (outside repo) capped at 3 attempts.
# - Runs scripts/verify.sh with a hard 45s timeout; exits 2 on failure.

set -euo pipefail

PAYLOAD="$(cat 2>/dev/null || true)"

# 1. Prevent infinite recursion when Stop hook already triggered a continuation
STOP_ACTIVE="$(printf '%s' "$PAYLOAD" | jq -r '.stop_hook_active // false' 2>/dev/null || echo 'false')"
if [ "$STOP_ACTIVE" = "true" ]; then
  exit 0
fi

# 2. Skip verification if no code files are dirty (prevents blocking Q&A turns)
CHANGED_CODE="$(git status --porcelain 2>/dev/null | awk '{print $2}' | grep -Ev '\.(md|txt|png|jpg|svg)$' || true)"
if [ -z "$CHANGED_CODE" ]; then
  exit 0
fi

# 3. Enforce 3-retry ceiling stored outside the repository
SESSION_ID="$(printf '%s' "$PAYLOAD" | jq -r '.session_id // "default"' 2>/dev/null || echo 'default')"
COUNTER_FILE="/tmp/factory-stop-retries-${SESSION_ID}"
RETRIES=0
[ -f "$COUNTER_FILE" ] && RETRIES="$(cat "$COUNTER_FILE" 2>/dev/null || echo 0)"

if [ "$RETRIES" -ge 3 ]; then
  echo "ESCALATE: verify.sh failed 3 times. Stop retrying and present the Founder Escape Hatch." >&2
  rm -f "$COUNTER_FILE"
  exit 0
fi

# 4. Run deterministic gate with hard timeout
ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
if ! timeout 45s "$ROOT_DIR/scripts/verify.sh" >/tmp/factory-verify-last.log 2>&1; then
  RETRIES=$((RETRIES + 1))
  echo "$RETRIES" > "$COUNTER_FILE"
  echo "STOP GATE FAILED (attempt ${RETRIES}/3). Fix the errors below (on attempt 2+, invoke @debugger):" >&2
  tail -n 40 /tmp/factory-verify-last.log >&2
  exit 2
fi

rm -f "$COUNTER_FILE"
exit 0
