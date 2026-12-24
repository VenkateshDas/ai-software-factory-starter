#!/usr/bin/env bash
# scripts/undo.sh — Takes back the last shipped task, all of it. Run again to go back one more.
#   --dry-run   only say what would be undone
# Never rewrites history: it adds a new commit that reverses the old one. Unsaved work is kept.
# With GitHub connected it opens a pull request, because the main branch there may be protected.
# It restores code only. It cannot restore database contents.

set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
. scripts/lib.sh

MAIN="$(default_branch)"
HERE="$(current_branch)"
sync_main
UNDONE="$(git log "$MAIN" --format=%B | sed -n 's/^Factory-Undoes: //p')"

# A shipped task is a merge of a factory/ branch, or a commit carrying its trailer.
TARGET=""
while IFS= read -r sha; do
  if printf '%s\n' "$UNDONE" | grep -x "$sha" >/dev/null; then continue; fi
  if git log -1 --format=%B "$sha" | grep -E '^Factory-Task: |^Merge pull request .*/factory/' >/dev/null; then TARGET="$sha"; break; fi
done <<EOT
$(git rev-list --first-parent "$MAIN")
EOT
[ -n "$TARGET" ] || { echo "Nothing to undo: no shipped task found on '$MAIN'."; exit 1; }

TITLE="$(git log -1 --format=%s "$TARGET")"
if [ "${1:-}" = "--dry-run" ]; then echo "Would undo: $TITLE ($(git log -1 --format=%cr "$TARGET"))"; exit 0; fi

ONLINE=0
if github_ready; then
  ONLINE=1
  WAITING="$(gh pr list --state open --json url,headRefName -q ".[] | select(.headRefName | startswith(\"undo/$(git rev-parse --short "$TARGET")\")) | .url" 2>/dev/null | head -n 1 || true)"
  if [ -n "$WAITING" ]; then echo "ALREADY WAITING: the undo of '$TITLE' takes effect once you press Merge here: $WAITING"; exit 0; fi
fi

STASHED=0
restore() {
  [ "$HERE" = detached ] || git switch -q "$HERE"
  if [ "$STASHED" = 1 ]; then git stash pop -q || echo "Your unsaved work is safe in 'git stash'."; fi
}
if [ -n "$(git status --porcelain)" ]; then git stash push -q -u -m "factory-undo"; STASHED=1; fi
trap restore EXIT
BRANCH="$MAIN"
if [ "$ONLINE" = 1 ]; then BRANCH="undo/$(git rev-parse --short "$TARGET")-$(date +%H%M%S)"; git switch -q -c "$BRANCH" "$MAIN"; else git switch -q "$MAIN"; fi

PARENT=()
if git rev-parse --verify -q "$TARGET^2" >/dev/null; then PARENT=(-m 1); fi
if ! git revert --no-commit ${PARENT[@]+"${PARENT[@]}"} "$TARGET" >/dev/null 2>&1; then
  git revert --abort
  if [ "$ONLINE" = 1 ]; then git switch -q "$MAIN"; git branch -q -D "$BRANCH"; fi
  echo "Could not undo '$TITLE' automatically: later changes build on it. Nothing was changed. Ask your agent to remove it as a new task." >&2
  exit 1
fi
git commit -q -m "Undo: $TITLE" -m "Factory-Undoes: $TARGET"

if [ "$ONLINE" = 1 ]; then
  git push -q -u origin "$BRANCH" || { echo "NOT UNDONE: could not send the undo to GitHub. It is saved on the branch '$BRANCH'." >&2; exit 1; }
  URL="$(gh pr create --base "$MAIN" --head "$BRANCH" --title "Undo: $TITLE" --body "Factory-Undoes: $TARGET")" || { echo "NOT UNDONE YET: the undo is on GitHub as '$BRANCH', but its pull request could not be opened." >&2; exit 1; }
  echo "UNDO READY: $TITLE"
  echo "It takes effect once you press Merge here: $URL"
else
  echo "UNDONE: $TITLE"
fi
if git_q diff --name-only "$TARGET^1" "$TARGET" | grep -Ei '(^|/)migrations?/|\.sql$' >/dev/null; then
  echo "WARNING: that change also altered the database. The code is back, but the database is not. Ask your agent for a reverse migration before deploying."
fi
if [ "$ONLINE" = 0 ] && git remote get-url origin >/dev/null 2>&1; then echo "This is on your computer only. Push '$MAIN' to update the live version."; fi
