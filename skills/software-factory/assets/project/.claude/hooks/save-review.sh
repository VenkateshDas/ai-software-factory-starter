#!/usr/bin/env bash
# .claude/hooks/save-review.sh — Saves the reviewer's own answer (Claude Code), so the agent that wrote the code
# does not get to write its review. The receipt lets ship.sh tell the two apart.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib.sh" || exit 0
IN="$(cat)"
[ "$(printf '%s' "$IN" | json_get agent_type)" = reviewer ] || exit 0
cd "$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
BRANCH="$(current_branch)"
[ "${BRANCH#factory/}" != "$BRANCH" ] || exit 0

# The answer is either handed back through a tool or is the last message.
TEXT="$(printf '%s' "$IN" | json_get tool_input.message)"
[ -n "$TEXT" ] || TEXT="$(printf '%s' "$IN" | json_get last_assistant_message)"
JSON="$(printf '%s\n' "$TEXT" | awk '{s = s $0 "\n"} END {a = index(s, "{"); b = 0; for (i = length(s); i > 0; i--) if (substr(s, i, 1) == "}") {b = i; break} if (a && b > a) print substr(s, a, b - a + 1)}')"
[ -n "$(printf '%s' "$JSON" | json_get verdict)" ] || exit 0

FILE=".factory/runs/${BRANCH#factory/}/03-review.json"
mkdir -p "$(dirname "$FILE")"
printf '%s\n' "$JSON" > "$FILE"
git hash-object --no-filters "$FILE" > "$(state_dir)/review-receipt"
exit 0
