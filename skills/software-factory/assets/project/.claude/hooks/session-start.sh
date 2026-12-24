#!/usr/bin/env bash
# .claude/hooks/session-start.sh — Tells the agent where things stand, so the user never has to.
set -uo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "[factory] Not a git project yet. Offer to run ./scripts/bootstrap.sh before building anything."; exit 0; }
cd "$ROOT" || exit 0
. scripts/lib.sh

rm -f "$(state_dir)"/stop-tries-*
BRANCH="$(current_branch)"
echo "[factory] branch=$BRANCH unsaved_files=$(git status --porcelain | grep -c .)"
if [ "${BRANCH#factory/}" != "$BRANCH" ]; then echo "[factory] Unfinished task: its notes are in .factory/runs/${BRANCH#factory/}/. Offer to continue it."; fi
if [ ! -f PRODUCT.md ]; then echo "[factory] No PRODUCT.md yet. For a new idea, use the start-here skill. For a specific change, make the change first."; fi
if [ "$(git config core.hooksPath)" != .githooks ] && [ ! -d .husky ]; then echo "[factory] Safety hooks are not set up. Run ./scripts/bootstrap.sh"; fi
if [ "${FACTORY_AUTO:-}" = 1 ]; then echo "[factory] Unattended run: nobody can answer questions. Take the safest default, record it, finish the task on its branch, run the review from the Shipping section and fix what it proves, but do not ship."; fi
exit 0
