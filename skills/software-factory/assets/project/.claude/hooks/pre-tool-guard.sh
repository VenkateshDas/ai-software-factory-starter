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

HARNESS='(\.claude/(hooks|agents|skills|settings)|\.mcp\.json|\.codex/|\.githooks/|\.github/workflows/|\.semgrep/|\.factory/test-removal-approved|scripts/(lib|verify|classify-diff|start-task|ship|undo|bootstrap|sync-codex)\.sh|scripts/(prove-tests|check-deps)\.mjs)'
REVIEW='03-review\.json'
REVIEW_MSG="The review is saved automatically when @reviewer answers. Writing it yourself would fake it. If it is missing, run @reviewer again. If it still is, tell the user; only they can choose --skip-review."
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
         case "$arg" in
           *..*) safe=0 ;;
           /tmp/?*|/private/tmp/?*|/var/folders/?*|/private/var/folders/?*) continue ;;
         esac
         case "${arg##*/}" in
           node_modules|.next|dist|build|coverage|.turbo|out|__pycache__|.pytest_cache|.vite) ;;
           *) safe=0 ;;
         esac ;;
    esac
  done
  set +f
  if [ $recursive = 1 ] && [ "$safe$targets" != 11 ]; then
    block "This would permanently delete a folder. Delete specific files, or ask the user."
  fi
}

check_discard() { # git restore <folder> / git checkout <version> -- <folder>
  local arg
  has "$1" '^git (restore|checkout .* --) ' || return 0
  if has "$1" ' (--staged|-S)( |$)' && ! has "$1" ' (--worktree|-W)( |$)'; then return 0; fi
  set -f
  for arg in ${1#git * }; do
    case "$arg" in -*) ;; *) if [ -d "$arg" ]; then set +f; block "This throws away every unsaved change in '$arg'. Name single files, or ask the user."; fi ;; esac
  done
  set +f
}

check_main() { # only ship.sh and undo.sh change the main branch
  local main
  if has "$1" '^git (merge|cherry-pick|rebase) (.* )?(origin/)?factory/'; then block "Task branches join the main branch only through ./scripts/ship.sh, so that the review cannot be skipped."; fi
  has "$1" '^git commit' || return 0
  if has "$CMD" '(start-task|git (switch|checkout)|(^|[;& ])cd |git -C )'; then return 0; fi
  command -v git >/dev/null 2>&1 && git rev-parse --git-dir >/dev/null 2>&1 && has_commits || return 0
  main="$(default_branch)"
  if [ "$(current_branch)" = "$main" ] && [ -n "$(cd "$(git rev-parse --show-toplevel)" && changed_code HEAD)" ]; then
    block "You are on '$main'. Run ./scripts/start-task.sh <short-name> first: your unsaved work comes along."
  fi
}

check_install() { # npm packages must exist before they are installed
  local arg names="" skip=0
  has "$1" '^(npm (i|install|add)|(pnpm|yarn|bun) add) ' || return 0
  command -v node >/dev/null 2>&1 || return 0
  set -f
  for arg in $(printf '%s' "$1" | cut -d' ' -f3- | tr -d "\"'"); do
    if [ $skip = 1 ]; then skip=0; continue; fi
    case "$arg" in
      --prefix|-C|--dir|--cwd|-w|--workspace|--filter|--registry|--tag) skip=1 ;;
      -*|.*|/*|*:*|\>*|[0-9]\>*) ;;
      @*/*|[A-Za-z0-9]*) names="$names $(printf '%s' "$arg" | sed -E 's/(.)@.*$/\1/')" ;;
    esac
  done
  # shellcheck disable=SC2086
  if [ -n "$names" ] && ! arg="$(node "$(dirname "${BASH_SOURCE[0]}")/../../scripts/check-deps.mjs" --names $names 2>&1)"; then set +f; block "$arg"; fi
  set +f
}

check_git() {
  if has "$1" '^git .*push' && has "$1" '(--force|--delete|--mirror| -[a-z]*[fd]( |$)| \+[^ ]| :[^ ])'; then block "Force-pushing or deleting on GitHub can destroy work."; fi
  if has "$1" '--no-verify|core\.hookspath' || has "$1" '^git commit( .*)? -[a-z]*n[a-z]*( |$)'; then block "The safety checks must stay on. Fix what they report."; fi
  if has "$1" '^git (reset .*--hard|clean .*-[a-z]*f|checkout (.* )?(-- )?\.( |$)|restore (.* )?\.( |$)|stash (drop|clear))' \
    || printf '%s\n' "$1" | grep -E '^git branch .*-D' >/dev/null; then
    block "This throws away work that cannot be recovered. To set work aside use ./scripts/start-task.sh --park; to undo a shipped change use ./scripts/undo.sh"
  fi
}

# A commit message or pull request text may mention dangerous commands. Take plain text out before looking.
BARE="$CMD"
if has "$CMD" '(^|[;&(] *)(git .*commit|gh )' && ! has "$CMD" '(bash|sh|zsh) -c|eval '; then
  BARE="$(printf '%s\n' "$CMD" | awk '
    { s = s $0 "\n" }
    END {
      open = "$(cat <<\047EOF\047\n"
      while (a = index(s, open)) { rest = substr(s, a + length(open)); b = index("\n" rest, "\nEOF\n"); if (!b) break; s = substr(s, 1, a - 1) "$(cat " substr(rest, b + 4) }
      text = "(^|[ \t])(-a?m|--message|--body|--title)[ =]*(\"[^\"`$]*\"|\047[^\047]*\047)"
      while (match(s, text)) s = substr(s, 1, RSTART - 1) " MESSAGE" substr(s, RSTART + RLENGTH)
      printf "%s", s
    }')"
fi

while IFS= read -r part; do
  part="$(printf '%s' "$part" | sed -E 's/^[[:space:](]+//; s/^([A-Z_][A-Z0-9_]*=[^ ]* +)*//')"
  case "$part" in
    '') continue ;;
    rm\ *|sudo\ rm\ *) check_rm "$part" ;;
    # Drop quoted text first, so a commit message can mention these words.
    git\ *)
      check_git "$(printf '%s' "$part" | sed -E "s/\"[^\"]*\"//g; s/'[^']*'//g")"
      plain="$(printf '%s' "$part" | sed -E "s/^git( +(-C|-c) +(\"[^\"]*\"|[^ ]+))+/git/")"
      if [ "$plain" != "$part" ]; then check_git "$(printf '%s' "$plain" | sed -E "s/\"[^\"]*\"//g; s/'[^']*'//g")"; fi
      check_discard "$plain"
      check_main "$plain" ;;
    npm\ *|pnpm\ *|yarn\ *|bun\ *) check_install "$part" ;;
  esac
  if has "$part" '(xargs|-exec) +(sudo +)?rm +-[a-z]*r'; then block "This would permanently delete many files at once."; fi
  if has "$part" '^find .* -delete'; then block "This would permanently delete many files at once."; fi
  if [ "${1:-}" != codex ] && has "$part" "$REVIEW" && has "$part" "^(tee|mv|cp|rm|truncate|sed .*-i|perl|python3?|node) |>[^&]*$REVIEW"; then block "$REVIEW_MSG"; fi
  if has "$part" '^(sudo +)?(tee|mv|rm|cp|chmod|truncate|sed +(-[a-z]+ +)*-i|perl +-[a-z]*i)' && has "$part" "$HARNESS"; then block "$HARNESS_MSG"; fi
  if has "$part" ">[[:space:]]*[\"']?[^ >&|]*$HARNESS"; then block "$HARNESS_MSG"; fi
  if has "$part" '^(env +)?(cat|head|tail|less|more|bat|grep|rg|sed|awk|cut|base64|xxd|strings|cp|mv|git +add) ' \
    && has "$(printf '%s' "$part" | sed -E 's/\.env\.(example|sample|template)( +(\.\/)?\.env(\.local)?( |$))?//g')" '[ /"'\'']\.env(\.[a-z]+)?(["'\'' ]|$)'; then
    block "$ENV_MSG"
  fi
done <<EOT
$(printf '%s\n' "$BARE" | awk '{gsub(/&&|\|\||;|\||\$\(|`/, "\n"); print}')
EOT

# Whole-command patterns
if has "$(printf '%s' "$BARE" | sed -E 's/\.env\.(example|sample|template)//g')" '(readFile(Sync)?|open|read_text|Path) *\([^)]*\.env'; then block "$ENV_MSG"; fi
if has "$BARE" '(echo|printf|printenv) [^;&|]*[A-Z0-9_]*(SECRET|API_?KEY|PRIVATE_?KEY|_KEY|TOKEN|PASSWORD)([^A-Za-z0-9_]|$)' && has "$BARE" '(printenv|(echo|printf) [^;&|]*\$)'; then block "This would print a secret into the chat. Check that it is set with: test -n \"\$NAME\""; fi
if has "$BARE" '(psql|mysql|sqlite3|supabase|wrangler).*(delete +from|update +[^ ]+ +set) ' && ! has "$BARE" ' where '; then block "Without WHERE this changes every record. Ask the user first, and confirm there is a backup."; fi
if has "$BARE" '(curl|wget)[^;&]*\|[[:space:]]*(sudo +)?(ba|z)?sh([[:space:]]|$)'; then block "Running a script straight from the internet is unsafe. Download it, read it, then run it."; fi
if has "$BARE" '(prisma +migrate +reset|prisma +db +push.*(--accept-data-loss|--force-reset)|supabase +db +reset.*--(linked|db-url)|drizzle-kit +push.*--force|rails +db:(drop|reset)|(^|[ ;&])dropdb )'; then block "This wipes a database. Write a migration that keeps existing data, or ask the user."; fi
if has "$BARE" '(psql|mysql|sqlite3|supabase|wrangler).*(drop +(table|database|schema)|truncate +)'; then block "This deletes saved data. Ask the user first, and confirm there is a backup."; fi

exit 0
