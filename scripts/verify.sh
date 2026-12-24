#!/usr/bin/env bash
# scripts/verify.sh — Runtime-agnostic deterministic quality & anti-gaming gate.
# Works identically under Claude Code, OpenAI Codex, .githooks/pre-push, and GitHub CI.
# Exits 0 only when all deterministic checks pass; exits 1 on failure.

set -euo pipefail

ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT_DIR"

BASE_REF="${VERIFY_BASE_REF:-HEAD}"
if git rev-parse --verify origin/main >/dev/null 2>&1; then
  BASE_REF="origin/main"
elif git rev-parse --verify main >/dev/null 2>&1; then
  BASE_REF="main"
fi

echo "==> [verify] Running deterministic gate in $ROOT_DIR (base: $BASE_REF)"

# ---------------------------------------------------------------------------
# 1. Anti-Test-Gaming & Client-Secret Diff Gate
# ---------------------------------------------------------------------------
echo "==> [verify 1/5] Anti-gaming & client-secret diff check..."
DIFF_TEXT="$(git diff "$BASE_REF" -- . ':!scripts/verify.sh' ':!.semgrep/*' ':!benchmarks/tasks/*' 2>/dev/null || true)"
UNTRACKED_TEXT="$(
  git ls-files --others --exclude-standard 2>/dev/null \
    | grep -Ev '^(scripts/verify\.sh|\.semgrep/|benchmarks/tasks/|\.factory/runs/)' \
    | while IFS= read -r f; do [ -f "$f" ] && sed 's/^/+/' "$f"; done || true
)"
ADDED_LINES="$(printf '%s\n%s\n' "$(printf '%s\n' "$DIFF_TEXT" | grep -E '^\+[^+]' || true)" "$UNTRACKED_TEXT")"

if [ -n "$ADDED_LINES" ]; then
  # Block newly added test-skipping or linter/type suppression directives
  GAMING_PATTERN='(\.(skip|only)\s*\(|xit\s*\(|xdescribe\s*\(|@pytest\.mark\.skip|@ts-ignore|@ts-expect-error|eslint-disable|gitleaks:allow|#\s*noqa)'
  if printf '%s\n' "$ADDED_LINES" | grep -Eq "$GAMING_PATTERN"; then
    echo "FAIL: Anti-gaming gate triggered. Newly added lines suppress tests, types, or linters:" >&2
    printf '%s\n' "$ADDED_LINES" | grep -En "$GAMING_PATTERN" >&2
    exit 1
  fi

  # Block leaking server-side secrets via public client env prefixes
  CLIENT_SECRET_PATTERN='(NEXT_PUBLIC_|VITE_|PUBLIC_)[A-Z0-9_]*(SECRET|PRIVATE_KEY|API_KEY|TOKEN|PASSWORD|SERVICE_ROLE)'
  if printf '%s\n' "$ADDED_LINES" | grep -Eq "$CLIENT_SECRET_PATTERN"; then
    echo "FAIL: Client-exposed secret env var detected (NEXT_PUBLIC_/VITE_ with secret name):" >&2
    printf '%s\n' "$ADDED_LINES" | grep -En "$CLIENT_SECRET_PATTERN" >&2
    exit 1
  fi

  # Block hardcoded fallback secrets (e.g. process.env.JWT_SECRET || "dev-secret")
  FALLBACK_SECRET_PATTERN='(SECRET|JWT_SECRET|API_KEY|SIGNING_KEY)[A-Za-z0-9_]*\s*(\|\||\?\?)\s*["'\''][^"'\'']+["'\'']'
  if printf '%s\n' "$ADDED_LINES" | grep -Eq "$FALLBACK_SECRET_PATTERN"; then
    echo "FAIL: Hardcoded fallback secret detected. Fail closed when env secret is missing:" >&2
    printf '%s\n' "$ADDED_LINES" | grep -En "$FALLBACK_SECRET_PATTERN" >&2
    exit 1
  fi
fi

# ---------------------------------------------------------------------------
# 2. Secret Scan (gitleaks if available, else built-in regex scanner)
# ---------------------------------------------------------------------------
echo "==> [verify 2/5] Secret scan..."
if command -v gitleaks >/dev/null 2>&1; then
  gitleaks detect --source . --no-git --redact --exit-code 1 >/dev/null || {
    echo "FAIL: gitleaks detected potential secrets in workspace." >&2
    exit 1
  }
else
  # Lightweight fallback for common high-confidence secret patterns
  SECRET_REGEX='(AKIA[0-9A-Z]{16}|sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{36}|-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----)'
  if printf '%s\n' "$ADDED_LINES" | grep -Eq "$SECRET_REGEX"; then
    echo "FAIL: High-confidence secret pattern detected in diff." >&2
    exit 1
  fi
fi

# ---------------------------------------------------------------------------
# 3. Stack-Aware Typecheck, Lint & Unit Tests
# ---------------------------------------------------------------------------
STACK_FOUND=0

if [ -f "package.json" ]; then
  STACK_FOUND=1
  echo "==> [verify 3/5] Node/TypeScript typecheck..."
  if grep -q '"typecheck"' package.json; then
    npm run -s typecheck
  elif [ -f "tsconfig.json" ]; then
    npx --no-install tsc --noEmit
  fi

  echo "==> [verify 4/5] Node/TypeScript lint..."
  if grep -q '"lint"' package.json; then
    npm run -s lint
  fi

  echo "==> [verify 5/5] Node/TypeScript tests..."
  if grep -q '"test"' package.json; then
    npm test --silent
  fi
fi

if [ -f "pyproject.toml" ] || [ -f "requirements.txt" ]; then
  STACK_FOUND=1
  echo "==> [verify 3-5/5] Python checks..."
  command -v ruff >/dev/null 2>&1 && ruff check .
  command -v mypy >/dev/null 2>&1 && mypy .
  command -v pytest >/dev/null 2>&1 && pytest -q
fi

if [ -f "go.mod" ]; then
  STACK_FOUND=1
  echo "==> [verify 3-5/5] Go checks..."
  go vet ./...
  go test ./...
fi

if [ -f "Cargo.toml" ]; then
  STACK_FOUND=1
  echo "==> [verify 3-5/5] Rust checks..."
  cargo clippy -- -D warnings
  cargo test
fi

if [ "$STACK_FOUND" -eq 0 ]; then
  echo "==> [verify 3-5/5] No app manifest at repo root (harness-only repo). Diff & secret gates passed."
fi

echo "PASS: All deterministic verification gates succeeded."
