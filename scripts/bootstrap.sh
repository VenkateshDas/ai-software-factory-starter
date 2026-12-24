#!/usr/bin/env bash
# scripts/bootstrap.sh — One-command Day-0 setup & self-healing doctor.
# Usage:
#   ./scripts/bootstrap.sh               # Wire hooks, permissions, and run health check
#   ./scripts/bootstrap.sh --with-skills # Also install ponytail, pstack, and superpowers skills

set -euo pipefail

ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT_DIR"

echo "==> [bootstrap] Setting up AI Software Factory Starter Kit..."

# 1. Ensure executable permissions on all harness scripts & hooks
chmod +x scripts/*.sh .githooks/* .claude/hooks/*.sh 2>/dev/null || true

# 2. Wire repo-local git hooks (ensures Codex + Claude parity on git push)
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git config core.hooksPath .githooks
  # Self-heal any orphaned worktrees from interrupted sessions
  git worktree prune 2>/dev/null || true
  echo "  [ok] Git hooks wired (.githooks) and worktrees pruned."
else
  echo "  [info] Not a git repo yet. Run 'git init' to enable branch safety & undo."
fi

# 3. Ensure transient run directory exists
mkdir -p .factory/runs

# 4. Check core prerequisites (non-blocking warnings for optional scanners)
for bin in git node npm; do
  if command -v "$bin" >/dev/null 2>&1; then
    echo "  [ok] $bin: $(command -v "$bin")"
  else
    echo "  [warn] Missing recommended tool: $bin"
  fi
done

for opt in gitleaks semgrep; do
  if command -v "$opt" >/dev/null 2>&1; then
    echo "  [ok] $opt (optional local scanner): installed"
  else
    echo "  [info] $opt not installed locally (CI will still run it; fallback regex active locally)."
  fi
done

# 5. Optional: Install community engineering skill packs
if [ "${1:-}" = "--with-skills" ]; then
  if command -v npx >/dev/null 2>&1; then
    echo "==> [bootstrap] Installing upstream skill packs (ponytail, pstack)..."
    npx -y skills add DietrichGebert/ponytail || echo "  [warn] Could not install ponytail (check network)."
    npx -y skills add backnotprop/pstack || echo "  [warn] Could not install pstack (check network)."
    echo "  [info] For Claude Code superpowers, run inside Claude: /plugin install superpowers@claude-plugins-official"
  else
    echo "  [warn] npx not found; skipping --with-skills."
  fi
fi

echo ""
echo "Ready! Start 'claude' or 'codex' and describe what you want to build in plain English."
