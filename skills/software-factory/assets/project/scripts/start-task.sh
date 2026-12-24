#!/usr/bin/env bash
# scripts/start-task.sh <short-slug> — Starts a task on its own branch with a run folder.
#   --park   save unfinished work on the current task's branch first, then start the new one

set -euo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "Not a git project yet. Run ./scripts/bootstrap.sh first." >&2; exit 1; }
cd "$ROOT"
. scripts/lib.sh

PARK=0
if [ "${1:-}" = "--park" ]; then PARK=1; shift; fi
SLUG="$(printf '%s' "${1:-task}" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-//' | cut -c1-32 | sed 's/-$//')"
TASK_ID="$(date +%Y%m%d-%H%M%S)-${SLUG:-task}"
BRANCH="factory/$TASK_ID"
HERE="$(current_branch)"

has_commits || git commit -q --allow-empty -m "Start project"
MAIN="$(default_branch)"
sync_main

if [ "${HERE#factory/}" != "$HERE" ]; then
  # Finished means: nothing unsaved, and already in main or safely on GitHub (its pull request can merge later).
  if [ -n "$(git status --porcelain)" ] || ! { git merge-base --is-ancestor HEAD "$MAIN" || [ "$(git rev-parse HEAD)" = "$(git rev-parse -q --verify '@{upstream}' 2>/dev/null)" ]; }; then
    if [ "$PARK" = 0 ]; then
      echo "UNFINISHED: '$HERE' is not shipped yet. Continue it, ship it with ./scripts/ship.sh, or set it aside with: ./scripts/start-task.sh --park ${SLUG:-task}" >&2
      exit 3
    fi
    if [ -n "$(git status --porcelain)" ]; then git add -A; git commit -q -m "Parked: unfinished work"; fi
  fi
  git switch -q "$MAIN"
fi

git switch -q -c "$BRANCH"
RUN_DIR=".factory/runs/$TASK_ID"
mkdir -p "$RUN_DIR/proof"
printf '{"task_id":"%s","branch":"%s","base_sha":"%s","run_dir":"%s","started_at":"%s"}\n' \
  "$TASK_ID" "$BRANCH" "$(git rev-parse HEAD)" "$RUN_DIR" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" | tee "$RUN_DIR/00-meta.json"
