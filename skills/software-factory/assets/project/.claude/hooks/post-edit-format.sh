#!/usr/bin/env bash
# .claude/hooks/post-edit-format.sh — Formats the edited file with the project's own formatter, if it has one.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib.sh" || exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

FILE="$(json_get tool_input.file_path)" || exit 0
[ -f "$FILE" ] || exit 0
case "$FILE" in
  *.ts|*.tsx|*.js|*.jsx|*.mjs|*.json|*.css)
    if [ -x node_modules/.bin/biome ]; then node_modules/.bin/biome format --write "$FILE"
    elif [ -x node_modules/.bin/prettier ]; then node_modules/.bin/prettier --write "$FILE"
    fi ;;
  *.py)
    if [ -x .venv/bin/ruff ]; then .venv/bin/ruff format "$FILE"
    elif command -v ruff >/dev/null 2>&1; then ruff format "$FILE"
    fi ;;
esac >/dev/null 2>&1
exit 0
