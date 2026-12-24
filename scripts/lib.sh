#!/usr/bin/env bash
# scripts/lib.sh — Shared helpers for the kit's scripts and hooks. Source it, don't run it.
# Must stay compatible with macOS's built-in bash 3.2 and BSD tools.

EMPTY_TREE="4b825dc642cb6eb9a060e54bf8d69288fbee4904"

# Files that belong to the kit itself, not to the user's app.
KIT_PATHS='^(\.claude/|\.codex/|\.agents/|\.githooks/|\.github/|\.semgrep/|\.factory/|\.mcp\.json$|AGENTS\.md$|CLAUDE\.md$|install\.sh$|tests/kit/|benchmarks/(tasks/|(run|grade|check-tasks)\.sh|score\.mjs)|scripts/(lib|bootstrap|verify|classify-diff|start-task|ship|undo|sync-codex)\.sh$|scripts/(check-deps|prove-tests)\.mjs$)'
DOC_FILES='\.(md|mdx|txt|png|jpe?g|gif|svg|ico|webp|pdf)$'
STYLE_FILES='\.(css|scss|sass|less)$'
TEST_FILES='(^|/)(tests?|__tests__|spec|e2e)/|[._-](test|spec)\.[A-Za-z]+$|(^|/)test_[^/]+\.py$|_test\.(go|py)$'

git_q() { git -c core.quotepath=off "$@"; }

has_commits() { git rev-parse --verify -q HEAD >/dev/null 2>&1; }

default_branch() {
  local b
  b="$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')"
  if [ -n "$b" ]; then echo "$b"; return; fi
  for b in main master; do
    if git rev-parse --verify -q "refs/heads/$b" >/dev/null || git rev-parse --verify -q "refs/remotes/origin/$b" >/dev/null; then
      echo "$b"; return
    fi
  done
  echo main
}

current_branch() { git symbolic-ref -q --short HEAD 2>/dev/null || echo "detached"; }

# Bring the local main branch up to date with GitHub, if that is possible without losing anything.
sync_main() {
  local main; main="$(default_branch)"
  git remote get-url origin >/dev/null 2>&1 || return 0
  if [ "$(current_branch)" = "$main" ]; then
    run_with_timeout 20 git fetch -q origin "$main" 2>/dev/null && git merge -q --ff-only "origin/$main" >/dev/null 2>&1
  else
    run_with_timeout 20 git fetch -q origin "$main:$main" 2>/dev/null
  fi || echo "Note: could not update '$main' from GitHub. Continuing with the copy on this computer." >&2
}

# The commit this work started from. An explicit ref ($1) always wins.
base_commit() {
  local explicit="${1:-}" main ref
  has_commits || { echo "$EMPTY_TREE"; return; }
  if [ -n "$explicit" ]; then
    git merge-base "$explicit" HEAD 2>/dev/null || git rev-parse --verify "$explicit^{commit}"
    return
  fi
  main="$(default_branch)"
  if [ "$(current_branch)" = "$main" ]; then ref="refs/remotes/origin/$main"; else ref="refs/heads/$main"; fi
  git rev-parse --verify -q "$ref" >/dev/null || ref="refs/remotes/origin/$main"
  git merge-base "$ref" HEAD 2>/dev/null || git rev-parse HEAD
}

untracked_files() { git_q ls-files --others --exclude-standard; }

# Everything changed since $1: committed, staged, unstaged and brand-new files.
changed_files() {
  { git_q diff --name-only "$1" --; untracked_files; } | sort -u | grep -v '^$' || true
}

# Changed files that belong to the user's app (kit files and docs removed).
changed_code() { changed_files "$1" | grep -Ev "$KIT_PATHS" | grep -Eiv "$DOC_FILES" || true; }

# Print "path:added line" for each new line in the files listed on stdin.
added_lines() {
  local base="$1" f
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    if git ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then
      git_q diff -U0 "$base" -- "$f" | awk -v f="$f" '/^@@/{body=1;next} body && /^\+/{print f ": " substr($0,2)}'
    elif LC_ALL=C grep -Iq . "$f" 2>/dev/null; then
      awk -v f="$f" '{print f ": " $0}' "$f"
    fi
  done
}

# A hash of the exact working-tree contents, the same before and after committing them.
tree_fingerprint() {
  local tmp index
  tmp="$(mktemp -d)"
  index="$(git rev-parse --git-path index)"
  [ -f "$index" ] && cp "$index" "$tmp/index"
  GIT_INDEX_FILE="$tmp/index" git add -A >/dev/null 2>&1 || true
  GIT_INDEX_FILE="$tmp/index" git write-tree
  rm -r "$tmp"
}

# Commits on the way to main that change the app without having gone through ship.sh or undo.sh.
unshipped_commits() { # unshipped_commits <from> <to>
  local c
  git rev-list --first-parent "$1..$2" 2>/dev/null | while IFS= read -r c; do
    git log -1 --format=%B "$c" | grep -Eq '^Factory-(Task|Undoes): ' && continue
    git_q diff --name-only "$c^1" "$c" -- 2>/dev/null | grep -Ev "$KIT_PATHS" | grep -Eiv "$DOC_FILES|$STYLE_FILES" | grep -q . || continue
    git log -1 --format='%h %s' "$c"
  done
}

github_ready() { git remote get-url origin >/dev/null 2>&1 && command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; }

state_dir() {
  local d
  d="$(git rev-parse --git-dir)/factory"
  mkdir -p "$d"
  echo "$d"
}

# json_get <a.b.c>  — reads JSON on stdin. Returns 3 when no JSON reader exists or the JSON is invalid.
json_get() {
  if command -v jq >/dev/null 2>&1; then
    jq -r ".$1 | if . == null then \"\" else . end" 2>/dev/null || return 3
  elif command -v python3 >/dev/null 2>&1; then
    python3 -I -c '
import json, sys
try: v = json.load(sys.stdin)
except ValueError: sys.exit(3)
for k in sys.argv[1].split("."):
    v = v.get(k) if isinstance(v, dict) else None
print("" if v is None else v if isinstance(v, str) else json.dumps(v))' "$1"
  elif command -v node >/dev/null 2>&1; then
    node -e '
let v; try { v = JSON.parse(require("fs").readFileSync(0, "utf8")); } catch { process.exit(3); }
for (const k of process.argv[1].split(".")) v = v == null ? null : v[k];
console.log(v == null ? "" : typeof v === "string" ? v : JSON.stringify(v));' "$1"
  else
    return 3
  fi
}

json_escape() { printf '%s' "$1" | tr '\n\t' '  ' | sed 's/\\/\\\\/g; s/"/\\"/g'; }

# json_array item... — prints ["a","b"]; safe with zero items on bash 3.2.
json_array() {
  local out="" item
  for item in "$@"; do out="$out${out:+,}\"$(json_escape "$item")\""; done
  printf '[%s]' "$out"
}

# Exit code 124 means it ran out of time. Older macOS versions have no `timeout`.
run_with_timeout() {
  local secs="$1"; shift
  if command -v timeout >/dev/null 2>&1; then timeout "$secs" "$@"
  elif command -v gtimeout >/dev/null 2>&1; then gtimeout "$secs" "$@"
  elif command -v perl >/dev/null 2>&1; then
    perl -e '
      my $s = shift; my $pid = fork; if (!$pid) { setpgrp; exec @ARGV or exit 127 }
      $SIG{ALRM} = sub { kill "TERM", -$pid; waitpid $pid, 0; exit 124 };
      alarm $s; waitpid $pid, 0; exit($? & 127 ? 1 : $? >> 8);' "$secs" "$@"
  else "$@"
  fi
}
