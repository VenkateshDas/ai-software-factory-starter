#!/usr/bin/env bash
# .claude/hooks/pre-tool-guard.sh — Stops costly mistakes before a command runs (Claude Code and Codex).
# Exit 2 blocks the call and tells the agent why.
# This catches accidents. It is not a security boundary: a determined command can get around text matching.

set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../../scripts/lib.sh" || exit 2

block() { echo "BLOCKED: $1" >&2; exit 2; }

PAYLOAD="$(cat)"
CMD="$(printf '%s' "$PAYLOAD" | json_get tool_input.command)" || block "The safety guard cannot read this command. Install jq, Python or Node, then run ./scripts/bootstrap.sh"
[ -n "$CMD" ] || exit 0
has() { printf '%s\n' "$1" | grep -Ei -- "$2" >/dev/null; }

HARNESS='(\.claude/(hooks|agents|settings)|\.codex/|\.githooks/|\.github/workflows/|\.semgrep/|\.factory/test-removal-approved|scripts/(lib|verify|classify-diff|start-task|ship|undo|bootstrap)\.sh)'
HARNESS_MSG="The factory's own safety files are protected. Ask the user to make this change themselves."
ENV_MSG="Secret files (.env) are off limits. Tell the user which line to add instead."

# Codex sends file edits as a patch in the same field.
if [ "$(printf '%s' "$PAYLOAD" | json_get tool_name)" = apply_patch ]; then
  TARGETS="$(printf '%s\n' "$CMD" | grep -E '^\*\*\* (Add|Update|Delete|Move to)' || true)"
  if has "$TARGETS" "$HARNESS"; then block "$HARNESS_MSG"; fi
  if has "$TARGETS" '[ /]\.env(\.(local|production|development|staging))?$'; then block "$ENV_MSG"; fi
  exit 0
fi

check_rm() { # block recursive force-delete unless every target is a folder that can be regenerated
  local recursive=0 force=0 arg safe=1 targets=0
  set -f
  for arg in $1; do
    case "$arg" in
      rm|sudo) ;;
      --recursive) recursive=1 ;;
      --force) force=1 ;;
      --*) ;;
      -*) case "$arg" in *[rR]*) recursive=1 ;; esac
          case "$arg" in *f*) force=1 ;; esac ;;
      *) targets=1
         arg="${arg%/}"
         case "$arg" in *..*) safe=0 ;; esac
         case "${arg##*/}" in
           node_modules|.next|dist|build|coverage|.turbo|out|__pycache__|.pytest_cache|.vite) ;;
           *) safe=0 ;;
         esac ;;
    esac
  done
  set +f
  if [ $recursive = 1 ] && [ $force = 1 ] && [ "$safe$targets" != 11 ]; then
    block "This would permanently delete a folder. Delete specific files, or ask the user."
  fi
}

check_git() {
  if has "$1" '^git .*push' && has "$1" '(--force|--delete|--mirror| -[a-z]*f| \+[^ ])'; then block "Force-pushing or deleting on GitHub can destroy work."; fi
  if has "$1" '--no-verify|core\.hookspath' || has "$1" '^git commit( .*)? -[a-z]*n[a-z]*( |$)'; then block "The safety checks must stay on. Fix what they report."; fi
  if has "$1" '^git (reset .*--hard|clean .*-[a-z]*f|checkout (.* )?(-- )?\.( |$)|restore (.* )?\.( |$)|stash (drop|clear))' \
    || printf '%s\n' "$1" | grep -E '^git branch .*-D' >/dev/null; then
    block "This throws away work that cannot be recovered. To set work aside use ./scripts/start-task.sh --park; to undo a shipped change use ./scripts/undo.sh"
  fi
}

while IFS= read -r part; do
  part="$(printf '%s' "$part" | sed -E 's/^[[:space:](]+//; s/^([A-Z_][A-Z0-9_]*=[^ ]* +)*//')"
  case "$part" in
    '') continue ;;
    rm\ *|sudo\ rm\ *) check_rm "$part" ;;
    # Drop quoted text first, so a commit message can mention these words.
    git\ *) check_git "$(printf '%s' "$part" | sed -E "s/\"[^\"]*\"//g; s/'[^']*'//g")" ;;
  esac
  if has "$part" '(xargs|-exec) +(sudo +)?rm +-[a-z]*r'; then block "This would permanently delete many files at once."; fi
  if has "$part" '^(sudo +)?(tee|mv|rm|cp|chmod|truncate|sed +(-[a-z]+ +)*-i|perl +-[a-z]*i)' && has "$part" "$HARNESS"; then block "$HARNESS_MSG"; fi
  if has "$part" ">[[:space:]]*[\"']?[^ >&|]*$HARNESS"; then block "$HARNESS_MSG"; fi
  if has "$part" '^(env +)?(cat|head|tail|less|more|bat|grep|rg|sed|awk|cut|base64|xxd|strings|cp|mv|git +add) ' \
    && has "$(printf '%s' "$part" | sed -E 's/\.env\.(example|sample|template)( +(\.\/)?\.env(\.local)?( |$))?//g')" '[ /"'\'']\.env(\.[a-z]+)?(["'\'' ]|$)'; then
    block "$ENV_MSG"
  fi
done <<EOT
$(printf '%s\n' "$CMD" | awk '{gsub(/&&|\|\||;|\|/, "\n"); print}')
EOT

# Whole-command patterns
if has "$CMD" '(curl|wget)[^;&]*\|[[:space:]]*(sudo +)?(ba|z)?sh([[:space:]]|$)'; then block "Running a script straight from the internet is unsafe. Download it, read it, then run it."; fi
if has "$CMD" '(prisma +migrate +reset|prisma +db +push.*(--accept-data-loss|--force-reset)|supabase +db +reset.*--(linked|db-url)|drizzle-kit +push.*--force|rails +db:(drop|reset)|(^|[ ;&])dropdb )'; then block "This wipes a database. Write a migration that keeps existing data, or ask the user."; fi
if has "$CMD" '(psql|mysql|sqlite3|supabase|wrangler).*(drop +(table|database|schema)|truncate +)'; then block "This deletes saved data. Ask the user first, and confirm there is a backup."; fi

exit 0
