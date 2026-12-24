#!/usr/bin/env bash
# .claude/hooks/pre-tool-guard.sh — Local mistake guardrail for Bash tool calls.
# Exits 2 to block dangerous commands and feed the reason back to Claude.
# Note: Local hooks are a mistake guardrail, NOT the sole security boundary.
# Real security boundaries are OS sandboxing + no prod secrets locally + GitHub CI/CODEOWNERS.

set -euo pipefail

PAYLOAD="$(cat)"
CMD="$(printf '%s' "$PAYLOAD" | jq -r '.tool_input.command // ""' 2>/dev/null || true)"

[ -z "$CMD" ] && exit 0

block() {
  echo "BLOCKED by pre-tool-guard: $1" >&2
  exit 2
}

# 1. Block destructive git push / hook bypasses
if printf '%s' "$CMD" | grep -Eiq 'git\s+push.*(--force|-f\b|\+main|\+master|--force-with-lease)'; then
  block "Force pushing or overwriting main/master is forbidden."
fi

if printf '%s' "$CMD" | grep -Eiq '(git\s+commit.*(--no-verify|\s-n\b)|HUSKY=0|core\.hooksPath)'; then
  block "Bypassing git hooks (--no-verify / -n / HUSKY=0 / core.hooksPath) is forbidden."
fi

# 2. Block destructive filesystem wipes
if printf '%s' "$CMD" | grep -Eiq '(rm\s+(-[a-zA-Z]*r[a-zA-Z]*f|-[a-zA-Z]*f[a-zA-Z]*r|-r\s+-f|-f\s+-r)|git\s+clean\s+-[a-zA-Z]*f[a-zA-Z]*d)'; then
  block "Recursive force delete (rm -rf / git clean -fd) is blocked. Remove specific files safely."
fi

# 3. Block reading/exfiltrating .env files via shell
if printf '%s' "$CMD" | grep -Eiq '(cat|head|tail|less|more|grep|sed|awk|base64|cp|mv|python3?|node)\b.*\.env(\.[a-zA-Z0-9_-]+)?\b' \
   && ! printf '%s' "$CMD" | grep -Eiq '\.env\.example'; then
  block "Accessing .env files is blocked to prevent secret leakage."
fi

# 4. Block self-tampering with harness / CI files via shell redirection or editors
if printf '%s' "$CMD" | grep -Eiq '(>|tee|sed\s+-i|mv|rm|chmod).*(\.claude/|scripts/verify\.sh|\.github/|\.githooks/|\.semgrep/)'; then
  block "Modifying harness, CI, or verification files is blocked."
fi

exit 0
