#!/usr/bin/env bash
# .claude/hooks/post-edit-format.sh — Fast (<300ms) single-file formatter ONLY.
# Intentionally does NOT run tsc or full lint here to avoid mid-refactor thrashing.

set -euo pipefail

PAYLOAD="$(cat)"
FILE_PATH="$(printf '%s' "$PAYLOAD" | jq -r '.tool_input.file_path // ""' 2>/dev/null || true)"

[ -z "$FILE_PATH" ] || [ ! -f "$FILE_PATH" ] && exit 0

case "$FILE_PATH" in
  *.ts|*.tsx|*.js|*.jsx|*.json|*.css|*.md)
    if command -v biome >/dev/null 2>&1; then
      biome format --write "$FILE_PATH" >/dev/null 2>&1 || true
    elif [ -x "./node_modules/.bin/prettier" ]; then
      ./node_modules/.bin/prettier --write "$FILE_PATH" >/dev/null 2>&1 || true
    fi
    ;;
  *.py)
    if command -v ruff >/dev/null 2>&1; then
      ruff format "$FILE_PATH" >/dev/null 2>&1 || true
    fi
    ;;
esac

exit 0
