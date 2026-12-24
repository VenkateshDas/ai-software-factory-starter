#!/usr/bin/env bash
# scripts/undo.sh — Safe 1-command undo of the last shipped change.
# Never force-pushes or rewrites history; creates a clean revert commit instead.

set -euo pipefail

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Error: Not inside a git repository." >&2
  exit 1
fi

if [ -n "$(git status --porcelain)" ]; then
  echo "You have unsaved changes. Stashing them safely before undoing..."
  git stash push -m "factory-undo-autostash-$(date +%s)"
fi

LAST_COMMIT="$(git log -1 --pretty='%h %s')"
echo "Reverting last shipped change: $LAST_COMMIT"

if git rev-parse --verify HEAD^2 >/dev/null 2>&1; then
  # Merge commit: revert against mainline parent 1
  git revert -m 1 --no-edit HEAD
else
  git revert --no-edit HEAD
fi

echo "Done! Your previous version is restored safely. (No history was lost.)"
