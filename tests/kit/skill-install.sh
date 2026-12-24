#!/usr/bin/env bash
# tests/kit/skill-install.sh — Installs the skill the way a user does, with the real "skills" command, then uses
# that copy to set up a project. Needs the network. Everything happens in throwaway folders.
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"; trap 'cd /; rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $1" >&2; exit 1; }
export HOME="$TMP/home" DISABLE_TELEMETRY=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
mkdir -p "$HOME" "$TMP/my app" "$TMP/run"; cd "$TMP/run"
skills() { npx --yes skills@1.5.18 "$@" </dev/null 2>&1; }

LIST="$(skills add "$REPO" --list)" || { echo "$LIST"; fail "the skills command cannot read this repository"; }
case "$LIST" in *software-factory*) ;; *) echo "$LIST"; fail "the skill is not found" ;; esac
case "$LIST" in *launch-check*|*rescue*) echo "$LIST"; fail "the kit's inner skills are offered on their own" ;; esac
skills add "$REPO" --skill software-factory -g -a claude-code codex -y >"$TMP/log" || { cat "$TMP/log"; fail "did not install"; }

SKILL="$HOME/.claude/skills/software-factory"
diff -r "$REPO/skills/software-factory" "$SKILL/" || fail "the installed copy is not complete"
[ -f "$HOME/.agents/skills/software-factory/SKILL.md" ] || fail "not where Codex and Pi Roam look"

cd "$TMP/my app"; git init -q -b main; echo '# My app' > README.md; git add -A; git commit -qm app
bash "$SKILL/scripts/install.sh" --yes "$PWD" >"$TMP/log" 2>&1 || { cat "$TMP/log"; fail "setting up a project failed"; }
[ -z "$(find .agents/skills -type l ! -exec test -e {} \; -print)" ] || fail "links to nowhere"
./scripts/verify.sh >"$TMP/log" 2>&1 || { cat "$TMP/log"; fail "the checks do not run in the new project"; }
echo "PASS: installs with one command, and that copy sets up a project"
