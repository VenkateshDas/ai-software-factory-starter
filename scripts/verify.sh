#!/usr/bin/env bash
# scripts/verify.sh — The one gate everything passes through (agents, git hooks, CI).
#
#   ./scripts/verify.sh          fast checks
#   ./scripts/verify.sh --full   also run the production build (ship.sh uses this)
#
# Exit 0 = nothing failed. Read the last line: "PASS WITH GAPS" means some things could NOT be checked.
# The result is also written to .factory/runs/last-verify.json.

set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
. scripts/lib.sh

FULL=0
[ "${1:-}" = "--full" ] && FULL=1

BASE="$(base_commit "${VERIFY_BASE_REF:-}")" || { echo "FAIL: cannot find base ref '${VERIFY_BASE_REF:-}'"; exit 1; }
TREE="$(tree_fingerprint)"
APPROVALS=".factory/test-removal-approved"
GAPS=()
TESTS_RAN=false
APPS=0
ROOT="$PWD"

report() {
  mkdir -p "$ROOT/.factory/runs"
  printf '{"status":"%s","tests_ran":%s,"gaps":%s,"failure":"%s","tree":"%s"}\n' \
    "$1" "$TESTS_RAN" "$(json_array ${GAPS[@]+"${GAPS[@]}"})" "$(json_escape "${2:-}")" "$TREE" > "$ROOT/.factory/runs/last-verify.json"
}
fail() {
  echo "FAIL: $1" >&2
  [ -n "${2:-}" ] && printf '%s\n' "$2" | cut -c1-240 | head -n 15 >&2
  cd "$ROOT" && rm -f "$(state_dir)/verified"
  report failed "$1"
  exit 1
}
gap() { GAPS+=("$1"); echo "  GAP: $1"; }
check() { # check <label> <command...>
  local label="$1"; shift
  echo "  - $label"
  "$@" </dev/null || fail "$label"
}

CHANGED="$(changed_files "$BASE")"
CODE="$(changed_code "$BASE")"
NEW_LINES="$(printf '%s\n' "$CODE" | added_lines "$BASE")"
ALL_NEW_LINES="$(printf '%s\n' "$CHANGED" | grep -Ev '^(tests/kit/|scripts/verify\.sh$)' | added_lines "$BASE")"

# --- 1. Nobody made the checks weaker -------------------------------------------------
echo "==> [1/4] Were tests or checks weakened?"
SUPPRESS='(^|[^A-Za-z0-9_.])(test|it|describe|suite|context)\.(skip|only|todo)[[:space:]]*\(|@pytest\.mark\.(skip|xfail)|pytest\.skip\(|unittest\.skip|t\.Skip\(|@ts-ignore|@ts-nocheck|@ts-expect-error[^A-Za-z]*$|eslint-disable|biome-ignore|gitleaks:allow|nosemgrep|#[[:space:]]*(noqa|type:[[:space:]]*ignore)'
# Short names like fit() are ordinary functions outside test files. @ts-expect-error is fine with a reason.
HITS="$({ printf '%s\n' "$NEW_LINES" | grep -E "$SUPPRESS"
  printf '%s\n' "$CODE" | grep -E "$TEST_FILES" | added_lines "$BASE" | grep -E ': (.*[^A-Za-z0-9_.])?(xit|xtest|xdescribe|fit|fdescribe)[[:space:]]*\('; } || true)"
[ -n "$HITS" ] && fail "New code switches off tests, types or lint rules. Fix the cause instead." "$HITS"

count_tests() { grep -Ec '(^|[^A-Za-z0-9_.])(test|it)(\.each[^(]*(\([^)]*\))?)?[[:space:]]*\(|^[[:space:]]*(async )?def test_|^func Test|#\[(tokio::)?test\]' || true; }
UNDOES="$(git log "$BASE..HEAD" --format=%B 2>/dev/null | sed -n 's/^Factory-Undoes: //p' || true)"
while IFS= read -r f; do
  [ -n "$f" ] || continue
  grep -Fxq "$f" "$APPROVALS" 2>/dev/null && continue
  before="$(git show "$BASE:$f" 2>/dev/null | count_tests)"
  for u in $UNDOES; do # undoing a feature takes its tests away too
    earlier="$(git show "$u^1:$f" 2>/dev/null | count_tests)"
    [ "$earlier" -lt "$before" ] && before="$earlier"
  done
  after=0
  [ -f "$f" ] && after="$(count_tests < "$f")"
  [ "$after" -lt "$before" ] && fail "Tests were removed from $f ($before before, $after now). Restore them, or ask the user to approve adding this path to $APPROVALS."
done <<EOT
$(git_q diff --no-renames --name-only "$BASE" -- | grep -Ev "$KIT_PATHS" | grep -E "$TEST_FILES" || true)
EOT

# --- 2. No secrets -------------------------------------------------------------------
echo "==> [2/4] Any passwords or keys exposed?"
HITS="$({ git_q ls-files; untracked_files; } | grep -E '(^|/)\.env(\.[^/]+)?$' | grep -Ev '\.(example|sample|template)$' || true)"
[ -n "$HITS" ] && fail "A .env file would be saved into the project history. Add it to .gitignore and untrack it." "$HITS"

KEYS='AKIA[0-9A-Z]{16}|(sk|rk)_live_[A-Za-z0-9]{16,}|whsec_[A-Za-z0-9]{24,}|sb_secret_[A-Za-z0-9_-]{16,}|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{40,}|xox[abprs]-[A-Za-z0-9-]{20,}|-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'
# "sk-" also ends ordinary words (task-, risk-), so such a key must stand alone and mix digits and capitals.
SK='(^|[^A-Za-z0-9_-])sk-[A-Za-z0-9_-]{24,}'
SK_LINES="$(printf '%s\n' "$ALL_NEW_LINES" | grep -E -- "$SK" | while IFS= read -r l; do
  printf '%s\n' "$l" | grep -oE -- "$SK" | grep '[0-9]' | grep -q '[A-Z]' && printf '%s\n' "$l"; done || true)"
HITS="$({ printf '%s\n' "$ALL_NEW_LINES" | grep -E -- "$KEYS"; printf '%s\n' "$SK_LINES"; } | grep . | cut -d: -f1 | sort -u || true)"
[ -n "$HITS" ] && fail "A real-looking secret key is in these files. Move it to .env, and replace the key if it was ever shared:" "$HITS"

# Public prefixes ship to every visitor's browser. Keys designed to be public (Firebase, Supabase anon, Mapbox) are fine.
PUBLIC_SECRET='(NEXT_PUBLIC|VITE|EXPO_PUBLIC|REACT_APP|NUXT_PUBLIC|PUBLIC)_([A-Z0-9_]*(SECRET|SECRET_KEY|PRIVATE_KEY|SERVICE_ROLE|SERVICE_ROLE_KEY|PASSWORD|DATABASE_URL)|[A-Z0-9_]*(OPENAI|ANTHROPIC|GEMINI|RESEND|SENDGRID|TWILIO|AWS|GITHUB)_[A-Z0-9_]*(KEY|TOKEN))([^A-Z0-9_]|$)'
HITS="$(printf '%s\n' "$NEW_LINES" | grep -E "$PUBLIC_SECRET" || true)"
[ -n "$HITS" ] && fail "A private key is named so that it is sent to every visitor's browser. Keep it on the server." "$HITS"

FALLBACK='(SECRET|API_KEY|SIGNING_KEY|PRIVATE_KEY|PASSWORD|_TOKEN)[A-Za-z0-9_]*["'\'']?[])]?[[:space:]]*(\|\||\?\?)[[:space:]]*["'\''`][^"'\''`]+'
HITS="$(printf '%s\n' "$NEW_LINES" | grep -E "$FALLBACK" || true)"
[ -n "$HITS" ] && fail "A secret has a hardcoded backup value. The app must refuse to start when it is missing." "$HITS"

# --- 3. Database tables are private by default (Supabase) -----------------------------
echo "==> [3/4] Is user data locked down?"
MIGRATIONS="$(printf '%s\n' "$CODE" | grep -E '(^|/)supabase/.*\.sql$' || true)"
if [ -n "$MIGRATIONS" ]; then
  flat_sql() { sed 's/--.*$//' "$@" | tr '[:upper:]\n\t' '[:lower:]  ' | tr -d '"' | tr -s ' '; }
  ALL_SQL="$({ git_q ls-files; untracked_files; } | grep -E '(^|/)supabase/.*\.sql$' | sort -u | while IFS= read -r f; do [ -f "$f" ] && flat_sql "$f"; done)"
  TABLES="$(printf '%s\n' "$MIGRATIONS" | while IFS= read -r f; do [ -f "$f" ] && flat_sql "$f" && echo; done \
    | grep -oE 'create table (if not exists )?[a-z0-9_.]+' | awk '{print $NF}' | sed 's/^public\.//' | grep -v '\.' | sort -u)"
  for t in $TABLES; do
    printf '%s\n' "$ALL_SQL" | grep -Eq "alter table (if exists )?(only )?(public\.)?$t enable row level security" \
      || fail "Database table '$t' has no Row Level Security, so anyone with your public key can read it. Enable it and add an ownership policy."
  done
fi

# --- 4. The app's own checks -----------------------------------------------------------
echo "==> [4/4] Does the app work?"
export CI=1

node_app() {
  local dir="$1" pm=npm deps
  command -v node >/dev/null 2>&1 || fail "Node.js is not installed, so $dir cannot be checked. Install it from https://nodejs.org"
  if   [ -f pnpm-lock.yaml ]; then pm=pnpm
  elif [ -f yarn.lock ]; then pm=yarn
  elif [ -f bun.lock ] || [ -f bun.lockb ]; then pm=bun
  fi
  has() { node -e 'const s=(require(process.cwd()+"/package.json").scripts||{})[process.argv[1]]; process.exit(s && !/no test specified/.test(s) ? 0 : 1)' "$1"; }
  deps="$(node -p 'const p=require(process.cwd()+"/package.json"); Object.keys({...p.dependencies,...p.devDependencies}).length')" \
    || fail "$dir/package.json is not valid"
  if [ "$deps" -gt 0 ] && [ ! -d node_modules ] && [ ! -f .pnp.cjs ]; then
    fail "Packages are not installed in $dir. Run: $pm install"
  fi
  if has typecheck; then check "types ($dir)" "$pm" run typecheck
  elif [ -f tsconfig.json ] && [ -x node_modules/.bin/tsc ]; then check "types ($dir)" node_modules/.bin/tsc --noEmit
  fi
  if has lint; then check "lint ($dir)" "$pm" run lint; fi
  if has test; then check "tests ($dir)" "$pm" run test; TESTS_RAN=true
  else gap "No automated tests in $dir"
  fi
  if [ "$FULL" = 1 ] && has build; then check "production build ($dir)" "$pm" run build; fi
}

python_app() {
  local dir="$1" run="" rc
  py() { # find a tool in the project's own environment first
    if [ -x ".venv/bin/$1" ]; then run=".venv/bin/$1"; elif command -v "$1" >/dev/null 2>&1; then run="$1"; else return 1; fi
  }
  if py ruff; then check "lint ($dir)" "$run" check .; else gap "ruff is not installed, so Python lint was skipped in $dir"; fi
  if grep -Eq '^\[(tool\.)?mypy' pyproject.toml mypy.ini 2>/dev/null && py mypy; then check "types ($dir)" "$run" .; fi
  if py pytest; then
    echo "  - tests ($dir)"
    "$run" -q </dev/null; rc=$?
    case "$rc" in 0) TESTS_RAN=true ;; 5) gap "No automated tests in $dir" ;; *) fail "tests ($dir)" ;; esac
  else gap "pytest is not installed, so Python tests were skipped in $dir"
  fi
}

go_app()   { check "vet ($1)" go vet ./...; check "tests ($1)" go test ./...; TESTS_RAN=true; }
rust_app() {
  if cargo clippy --version >/dev/null 2>&1; then check "lint ($1)" cargo clippy -- -D warnings; fi
  check "tests ($1)" cargo test; TESTS_RAN=true
}

ALL_FILES="$({ git_q ls-files; untracked_files; } | sort -u)"
app_dirs() { printf '%s\n' "$ALL_FILES" | grep -E "(^|/)($1)$" | awk -F/ 'NF<=4' | sed -E 's#(^|/)[^/]+$##; s#^$#.#' | sort -u; }
run_in() { # run_in <function> <dir>
  APPS=$((APPS + 1))
  cd "$ROOT/$2" || fail "Cannot open $2"
  "$1" "$2"
  cd "$ROOT" || exit 1
}

NODE_DIRS="$(app_dirs 'package\.json')"
# A workspace root already runs its packages' checks.
if [ -f pnpm-workspace.yaml ] || grep -q '"workspaces"' package.json 2>/dev/null; then NODE_DIRS="."; fi
while IFS= read -r d; do [ -n "$d" ] && run_in node_app "$d"; done <<EOT
$NODE_DIRS
EOT
while IFS= read -r d; do [ -n "$d" ] && run_in python_app "$d"; done <<EOT
$(app_dirs 'pyproject\.toml|requirements\.txt')
EOT
while IFS= read -r d; do [ -n "$d" ] && run_in go_app "$d"; done <<EOT
$(app_dirs 'go\.mod')
EOT
if [ -f Cargo.toml ]; then run_in rust_app .; fi

if [ "$APPS" -eq 0 ] && printf '%s\n' "$ALL_FILES" | grep -Ev "$KIT_PATHS" | grep -Eq '\.(js|mjs|jsx|ts|tsx|py|rb|php|java|swift|kt|cs|html)$'; then
  gap "No supported project file found (package.json, pyproject.toml, go.mod, Cargo.toml), so the app itself was not tested"
fi

# Remember what passed so hooks don't re-check identical files. Checks may write files, so hash again.
echo "$(tree_fingerprint) $BASE" > "$(state_dir)/verified"
if [ "${#GAPS[@]}" -gt 0 ]; then
  report passed_with_gaps
  echo "PASS WITH GAPS: nothing failed, but ${#GAPS[@]} thing(s) could not be checked. Tell the user."
elif [ "$APPS" -eq 0 ]; then
  report nothing_to_test
  echo "PASS: no app code to test yet."
else
  report passed
  echo "PASS: every check succeeded."
fi
