#!/usr/bin/env bash
# scripts/start-task.sh — Deterministically starts a new factory task.
# Creates a clean feature branch `factory/<task-id>` (never works directly on main)
# and initializes `.factory/runs/<task-id>/00-meta.json` with base_sha.
#
# Usage: ./scripts/start-task.sh <short-slug>

set -euo pipefail

SLUG="${1:-task}"
SAFE_SLUG="$(printf '%s' "$SLUG" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-|-$//g' | cut -c1-32)"
TASK_ID="$(date +%Y%m%d-%H%M%S)-${SAFE_SLUG}"
BRANCH="factory/${TASK_ID}"

ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT_DIR"

BASE_SHA="$(git rev-parse HEAD 2>/dev/null || echo 'none')"
RUN_DIR=".factory/runs/${TASK_ID}"
mkdir -p "$RUN_DIR/proof"

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git checkout -q -b "$BRANCH"
fi

cat > "$RUN_DIR/00-meta.json" <<EOF
{
  "task_id": "${TASK_ID}",
  "branch": "${BRANCH}",
  "base_sha": "${BASE_SHA}",
  "started_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF

echo "{\"task_id\":\"${TASK_ID}\",\"branch\":\"${BRANCH}\",\"base_sha\":\"${BASE_SHA}\",\"run_dir\":\"${RUN_DIR}\"}"
