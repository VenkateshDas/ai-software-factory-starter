#!/usr/bin/env bash
# scripts/bootstrap.sh — Sets this computer up for the project and checks its health. Safe to run any time.

set -uo pipefail
cd "$(git rev-parse --show-toplevel 2>/dev/null || dirname "$(dirname "${BASH_SOURCE[0]}")")" || exit 1
PROBLEMS=0
ok()   { echo "  [ok]   $1"; }
todo() { echo "  [todo] $1"; }
need() { echo "  [NEED] $1"; PROBLEMS=$((PROBLEMS + 1)); }

echo "AI Software Factory: setup and health check"
if ! command -v git >/dev/null 2>&1; then
  need "Git is missing. On a Mac run: xcode-select --install. Elsewhere: https://git-scm.com"
  exit 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git init -q -b main && ok "Started a project history (git), so every change can be undone"
fi
. scripts/lib.sh
chmod +x scripts/*.sh .githooks/* .claude/hooks/*.sh 2>/dev/null
mkdir -p .factory/runs

HOOKS="$(git config core.hooksPath || true)"
if [ -z "$HOOKS" ] || [ "$HOOKS" = .githooks ]; then
  git config core.hooksPath .githooks; ok "Safety checks run before anything leaves this computer"
else
  todo "You already use git hooks in '$HOOKS'. Add this line to its pre-push file: ./scripts/verify.sh"
fi
if [ -n "$(git config user.email)" ]; then ok "Git knows who you are"
else need "Tell git who you are: git config --global user.name \"Your Name\" && git config --global user.email \"you@example.com\""; fi

if command -v node >/dev/null 2>&1; then
  if [ "$(node -p 'process.versions.node.split(".")[0]')" -ge 20 ]; then ok "Node.js $(node -v)"; else need "Node.js $(node -v) is too old. Install the LTS version from https://nodejs.org"; fi
elif command -v jq >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1; then todo "Node.js is missing. Web apps need it: https://nodejs.org"
else need "Node.js is missing, and the safety guard needs it. Install the LTS version from https://nodejs.org"; fi

AGENT=0
if command -v claude >/dev/null 2>&1; then
  AGENT=1; V="$(claude --version 2>/dev/null | grep -oE '^[0-9]+' || echo 0)"
  if [ "$V" -ge 2 ]; then ok "Claude Code"; else todo "The claude command in your terminal is too old for this kit. Run: claude update. The desktop app has its own version and is not affected"; fi
fi
if command -v codex >/dev/null 2>&1; then AGENT=1; ok "Codex (open it here once, trust the project, then approve the hooks with /hooks)"; fi
[ $AGENT = 1 ] || todo "No coding agent found on the command line. Desktop apps are fine too: https://claude.com/claude-code"

if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then ok "GitHub is connected: 'Ship it' opens a pull request"
else todo "Optional: connect GitHub for an online backup and a second round of checks. Install https://cli.github.com then run: gh auth login"; fi
if grep -q '@owner' .github/CODEOWNERS 2>/dev/null; then todo "Optional: replace @owner in .github/CODEOWNERS with your GitHub name"; fi

echo
if [ $PROBLEMS = 0 ]; then echo "Ready. Open your coding agent in this folder and say: I want to build..."
else echo "$PROBLEMS thing(s) marked NEED must be fixed first. You can paste this output to your agent and ask for help."; fi
[ $PROBLEMS = 0 ]
