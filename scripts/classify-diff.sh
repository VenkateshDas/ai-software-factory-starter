#!/usr/bin/env bash
# scripts/classify-diff.sh — Deterministic post-diff router.
# Inspects actual git changes (never relies on LLM self-classification) and outputs JSON
# indicating which specialists must wake up and the task's Risk Level (green|amber|red).

set -euo pipefail

BASE_REF="${1:-}"
if [ -z "$BASE_REF" ]; then
  if git rev-parse --verify origin/main >/dev/null 2>&1; then
    BASE_REF="origin/main"
  elif git rev-parse --verify main >/dev/null 2>&1; then
    BASE_REF="main"
  else
    BASE_REF="HEAD"
  fi
fi

# Collect changed files across committed branch diff, staged, and unstaged changes (excluding transient .factory/runs/)
CHANGED_FILES="$(
  {
    git diff --name-only "$BASE_REF" 2>/dev/null || true
    git diff --name-only --cached 2>/dev/null || true
    git ls-files --others --exclude-standard 2>/dev/null || true
  } | grep -Ev '^\.factory/runs/' | sort -u | grep -v '^$' || true
)"

DIFF_CONTENT="$(
  {
    git diff "$BASE_REF" 2>/dev/null || true
    git ls-files --others --exclude-standard 2>/dev/null \
      | grep -Ev '^\.factory/runs/' \
      | while IFS= read -r f; do [ -f "$f" ] && cat "$f"; done || true
  }
)"

code_review=false
security_audit=false
migration_guard=false
ui_verify=false
risk_level="green"
reasons=()

if [ -z "$CHANGED_FILES" ]; then
  cat <<'EOF'
{"risk_level":"green","code_review":false,"security_audit":false,"migration_guard":false,"ui_verify":false,"changed_count":0,"reasons":["No changed files detected"]}
EOF
  exit 0
fi

changed_count="$(printf '%s\n' "$CHANGED_FILES" | wc -l | tr -d ' ')"

# Non-doc code changes trigger unified @reviewer
if printf '%s\n' "$CHANGED_FILES" | grep -Evq '\.(md|txt|png|jpg|jpeg|svg|gif|ico)$'; then
  code_review=true
  reasons+=("Non-documentation files modified")
fi

# UI / frontend changes trigger @verifier
if printf '%s\n' "$CHANGED_FILES" | grep -Eq '(\.(tsx|jsx|css|scss|html|vue|svelte)$|(^|/)components/|(^|/)pages/|(^|/)app/|(^|/)public/|(^|/)ui/)'; then
  ui_verify=true
  reasons+=("Frontend or UI files modified")
fi

# Security-sensitive paths or diff patterns enable AppSec checklist inside @reviewer
if printf '%s\n' "$CHANGED_FILES" | grep -Eiq '(auth|login|session|cookie|jwt|oauth|rbac|permission|billing|stripe|payment|webhook|middleware|server\.|api/|routes/|package\.json|package-lock\.json|pnpm-lock\.yaml|requirements\.txt|\.env|security)' \
   || printf '%s\n' "$DIFF_CONTENT" | grep -Eiq '(authorization|set-cookie|jwt|stripe|password|secret|token|req\.params|req\.body|dangerouslySetInnerHTML|innerHTML|eval\(|child_process)'; then
  security_audit=true
  risk_level="amber"
  reasons+=("Auth, API, billing, dependency, or security-sensitive code touched")
fi

# DB schema / migration / destructive SQL triggers @data-migration-guard + Red risk
if printf '%s\n' "$CHANGED_FILES" | grep -Eiq '(migration|schema|prisma|drizzle|\.sql$|db/|database/|models/)' \
   || printf '%s\n' "$DIFF_CONTENT" | grep -Eiq '(DROP TABLE|DROP COLUMN|ALTER TABLE|TRUNCATE|DELETE FROM|CREATE TABLE)'; then
  migration_guard=true
  risk_level="red"
  reasons+=("Database schema, migration, or data-model files touched")
fi

# Billing or auth deletions escalate to Red risk
if printf '%s\n' "$CHANGED_FILES" | grep -Eiq '(auth|billing|stripe|payment|rbac|permission)'; then
  risk_level="red"
fi

# Format reasons as JSON array safely using node or jq or python
if command -v node >/dev/null 2>&1; then
  node -e '
    const [risk, cr, sa, mg, ui, cnt, ...reasons] = process.argv.slice(1);
    console.log(JSON.stringify({
      risk_level: risk,
      code_review: cr === "true",
      security_audit: sa === "true",
      migration_guard: mg === "true",
      ui_verify: ui === "true",
      changed_count: Number(cnt),
      reasons
    }));
  ' "$risk_level" "$code_review" "$security_audit" "$migration_guard" "$ui_verify" "$changed_count" "${reasons[@]}"
else
  printf '{"risk_level":"%s","code_review":%s,"security_audit":%s,"migration_guard":%s,"ui_verify":%s,"changed_count":%s}\n' \
    "$risk_level" "$code_review" "$security_audit" "$migration_guard" "$ui_verify" "$changed_count"
fi
