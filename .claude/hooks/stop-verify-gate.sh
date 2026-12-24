#!/usr/bin/env bash
# .claude/hooks/stop-verify-gate.sh — The agent cannot say "done" while checks fail (Claude Code and Codex).
# Covers committed and uncommitted work. Skips files that already passed. Gives up loudly after 3 tries.

set -uo pipefail
SESSION_JSON="$(cat)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
cd "$ROOT" || exit 0
. scripts/lib.sh

BASE="$(base_commit)"
[ -n "$(changed_code "$BASE")" ] || exit 0

STATE="$(state_dir)"
[ "$(cat "$STATE/verified" 2>/dev/null)" = "$(tree_fingerprint) $BASE" ] && exit 0

tell_user() { printf '{"systemMessage":"%s"}\n' "$(json_escape "$1")"; exit 0; }

SESSION="$(printf '%s' "$SESSION_JSON" | json_get session_id | tr -cd 'A-Za-z0-9_-')"
COUNTER="$STATE/stop-tries-${SESSION:-default}"
LOG="$STATE/verify.log"
run_with_timeout "${FACTORY_VERIFY_TIMEOUT:-240}" ./scripts/verify.sh > "$LOG" 2>&1
RC=$?
if [ "$RC" = 0 ]; then rm -f "$COUNTER"; exit 0; fi
if [ "$RC" = 124 ]; then tell_user "The checks took too long and were stopped, so this work is NOT verified. Ask me to run ./scripts/verify.sh."; fi

TRIES=$(( $(cat "$COUNTER" 2>/dev/null || echo 0) + 1 ))
if [ "$TRIES" -gt 3 ]; then
  rm -f "$COUNTER"
  tell_user "NOT READY: the checks still fail after 3 repair attempts. Do not ship this. You can ask me to simplify it, try another approach, or set it aside."
fi
echo "$TRIES" > "$COUNTER"
{
  echo "The checks failed, so this is not done (repair attempt $TRIES of 3)."
  if [ "$TRIES" -ge 2 ]; then echo "Guessing has not worked: follow the root-cause skill before changing anything else."; fi
  if [ "$TRIES" = 3 ]; then echo "If you cannot fix it now, tell the user plainly that it is not working and give the three ways out from AGENTS.md."; fi
  tail -n 40 "$LOG"
} >&2
exit 2
