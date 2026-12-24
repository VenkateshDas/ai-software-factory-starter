#!/usr/bin/env bash
# scripts/ship.sh "Plain summary" — Ships the current task. Run only after the user says to ship.
#
#   With GitHub connected (gh CLI signed in): pushes the branch and opens a pull request.
#   Without it, or with --local: merges into the main branch on this computer.
#   --skip-review "reason": the user knowingly ships without a passing review. Recorded in history.

set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
. scripts/lib.sh

LOCAL=0; SKIP=""; SUMMARY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --local) LOCAL=1 ;;
    --skip-review) SKIP="${2:?--skip-review needs a reason}"; shift ;;
    *) SUMMARY="$1" ;;
  esac
  shift
done
stop() { echo "NOT SHIPPED: $1" >&2; exit 1; }

BRANCH="$(current_branch)"
MAIN="$(default_branch)"
TASK_ID="${BRANCH#factory/}"
[ "$TASK_ID" != "$BRANCH" ] || stop "You are on '$BRANCH', not a task branch. Start with ./scripts/start-task.sh"
RUN_DIR=".factory/runs/$TASK_ID"
SUMMARY="${SUMMARY:-$TASK_ID}"

sync_main

# Check before committing, so a secret never enters history.
./scripts/verify.sh --full || stop "The checks failed. See the message above."
if [ -n "$(git status --porcelain)" ]; then git add -A; git commit -q -m "$SUMMARY"; fi
if git merge-base --is-ancestor HEAD "$MAIN"; then stop "There is nothing new to ship."; fi

# Required reviews must exist, pass, and cover the code as it is now.
CLASS="$(./scripts/classify-diff.sh)"
RISK="$(printf '%s' "$CLASS" | json_get risk_level)"
need() { # need <classify flag> <report file> <who>
  [ "$(printf '%s' "$CLASS" | json_get "$1")" = true ] || return 0
  [ -z "$SKIP" ] || return 0
  local f="$RUN_DIR/$2" sha
  [ -f "$f" ] || stop "$3 has not checked this change yet ($f is missing)."
  [ "$(json_get verdict < "$f")" = PASS ] || stop "$3 did not pass this change. See $f."
  sha="$(json_get reviewed_sha < "$f")"
  git rev-parse --verify -q "${sha:-none}^{commit}" >/dev/null || stop "$f must name the commit it checked in \"reviewed_sha\"."
  [ -z "$(git_q diff --name-only "$sha" HEAD -- | grep -Eiv "$DOC_FILES" || true)" ] || stop "The code changed after $3 checked it. Run that check again."
}
need code_review 03-review.json "@reviewer"
need migration_guard 03-migration.json "@data-migration-guard"
need ui_verify 04-verify.json "@verifier"

# Bring in anything that landed on main meanwhile, then re-check the combination.
if ! git merge-base --is-ancestor "$MAIN" HEAD; then
  git merge -q --no-edit "$MAIN" >/dev/null 2>&1 || { git merge --abort; stop "This clashes with a newer change on $MAIN. Merge $MAIN into this branch, resolve it, and try again."; }
  ./scripts/verify.sh --full || stop "The checks fail when combined with the newest version of $MAIN."
fi

TRAILERS="Factory-Task: $TASK_ID
Factory-Risk: $RISK"
if [ -n "$SKIP" ]; then TRAILERS="$TRAILERS
Factory-Review: skipped ($SKIP)"; fi

if [ "$LOCAL" = 0 ] && git remote get-url origin >/dev/null 2>&1 && command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
  git push -q -u origin "$BRANCH"
  URL="$(gh pr view "$BRANCH" --json url,state -q 'select(.state=="OPEN").url' 2>/dev/null || true)"
  [ -n "$URL" ] || URL="$(gh pr create --base "$MAIN" --head "$BRANCH" --title "$SUMMARY" --body "$TRAILERS")"
  echo "PULL REQUEST READY: $URL"
  echo "It joins '$MAIN' once the checks there are green and you press Merge."
else
  git switch -q "$MAIN"
  git merge -q --no-ff "$BRANCH" -m "$SUMMARY" -m "$TRAILERS"
  git branch -q -d "$BRANCH"
  echo "SHIPPED to '$MAIN' on this computer: $SUMMARY"
  echo "To take it back: ./scripts/undo.sh"
fi
