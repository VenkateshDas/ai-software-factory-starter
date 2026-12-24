#!/usr/bin/env bash
# scripts/classify-diff.sh [base-ref] — Decides, from the real diff, whether a change needs the
# review before shipping (all of them do, unless plainly harmless), what that review should focus on, and how risky the change is. Prints one line of JSON. Never relies on the agent's own opinion.

set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
. scripts/lib.sh

BASE="$(base_commit "${1:-}")"
ALL="$(changed_files "$BASE")"
CODE="$(changed_code "$BASE")"
HARNESS="$(printf '%s\n' "$ALL" | grep -E "$KIT_PATHS" | grep -Ev '^\.factory/(debt-ledger|app-map)\.md$' || true)"

# Every app change is reviewed unless it is plainly harmless: styling, comments, or only words on a page.
LOOKS='\.(css|scss|sass|less)$|(^|/)(\.gitignore|\.env\.example|\.editorconfig|\.prettierrc(\.json)?|LICENSE)$'
PAGES='\.(tsx|jsx|html|vue|svelte|astro)$'
meaning() { # a file without whole-line comments and, on pages, without plain words before a closing tag
  case "$1" in
    *.py|*.rb) sed -E '/^[[:space:]]*#/d' ;;
    *.[jt]s|*.[mc][jt]s|*.go|*.rs) sed -E '/^[[:space:]]*\/\//d' ;;
    *) if printf '%s\n' "$1" | grep -Eq "$PAGES"; then sed -E "s#>[^<>{}=;()&|]*</#></#g"; else cat; fi ;;
  esac
}
APP=""; WORDS=false
while IFS= read -r f; do
  [ -n "$f" ] || continue
  if printf '%s\n' "$f" | grep -Eq "$TEST_FILES|$LOOKS"; then
    if printf '%s\n' "$f" | grep -Eq "$LOOKS"; then WORDS=true; fi
    continue
  fi
  if [ -f "$f" ] && git cat-file -e "$BASE:$f" 2>/dev/null \
    && [ "$(git show "$BASE:$f" | meaning "$f" | git hash-object --stdin)" = "$(meaning "$f" < "$f" | git hash-object --stdin)" ]; then
    if printf '%s\n' "$f" | grep -Eq "$PAGES"; then WORDS=true; fi
    continue
  fi
  APP="$APP$f
"
done <<EOT
$CODE
EOT

# Added and removed lines: deleting a permission check is as risky as adding one.
ADDED="$(printf '%s\n' "$APP" | added_lines "$BASE" | sed 's/^[^:]*: //')"
REMOVED="$(printf '%s\n' "$APP" | while IFS= read -r f; do
  [ -n "$f" ] && git_q diff -U0 "$BASE" -- "$f" | awk '/^@@/{body=1;next} body && /^-/{print substr($0,2)}'
done || true)"

code_review=false; ui_verify=false; access=false; money=false; data=false
risk=green
reasons=()
count() { printf '%s\n' "$1" | grep -c . || true; }
paths() { printf '%s\n' "$APP" | grep -Ei "$1" >/dev/null; }
lines() { printf '%s\n%s\n' "$ADDED" "$REMOVED" | grep -Ei "$1" >/dev/null; }

# Many apps keep their data shape in ordinary code (db.ts, store.js), not in SQL or a schema file.
# Compare the field names in those files before and after the change.
DATA_FILE='(^|/)(db|database|data|stores?|storage|persistence|repositor(y|ies)|entit(y|ies)|schemas?|models?)[/._-]|[._-](db|store|storage|repository|entity|schema|model)\.[A-Za-z]+$'
DATA_CODE='localStorage\.setItem|AsyncStorage\.setItem|writeFile(Sync)?\(|(pg|mysql|sqlite)Table\(|new (mongoose\.)?Schema\(|declarative_base|DeclarativeBase'
fields() { # names used as "name:" keys or as Python columns, comments left out
  sed -E 's#^[[:space:]]*(//|\*|/\*|\#).*$##; s#[[:space:]]//.*$##' \
    | grep -oE "[A-Za-z_][A-Za-z0-9_]*[\"']?\\??:([^:]|$)|^[[:space:]]+[a-z_][a-z0-9_]*[[:space:]]*=[[:space:]]*(db\.|models\.|sa\.)?(Column|mapped_column|[A-Z][A-Za-z]*Field)\(" \
    | grep -oE '[A-Za-z_][A-Za-z0-9_]*' | grep -Ev '^(db|models|sa|Column|mapped_column|[A-Z][A-Za-z]*Field|default|case|https?)$' | sort -u || true
}
GONE=""; NEW=""
while IFS= read -r f; do
  [ -n "$f" ] || continue
  before="$(git show "$BASE:$f" 2>/dev/null || true)"
  [ -n "$before" ] || continue
  after=""; if [ -f "$f" ]; then after="$(cat "$f")"; fi
  printf '%s\n' "$f" | grep -Ei "$DATA_FILE" >/dev/null || printf '%s\n' "$before" | grep -E "$DATA_CODE" >/dev/null || continue
  b="$(printf '%s\n' "$before" | fields)"; a="$(printf '%s\n' "$after" | fields)"
  GONE="$GONE $(comm -23 <(printf '%s\n' "$b") <(printf '%s\n' "$a") | tr '\n' ' ')"
  NEW="$NEW $(comm -13 <(printf '%s\n' "$b") <(printf '%s\n' "$a") | tr '\n' ' ')"
done <<EOT
$APP
EOT
GONE="$(echo $GONE | cut -c1-120)"; NEW="$(echo $NEW | cut -c1-120)"

n_app="$(count "$APP")"

if [ "$WORDS" = true ]; then ui_verify=true; reasons+=("Wording or styling changed"); fi
if [ "$n_app" -gt 0 ]; then
  code_review=true; risk=amber; reasons+=("App code changed")
  if paths '\.(tsx|jsx|css|scss|html|vue|svelte|astro)$|(^|/)(components|pages|public|ui)/' || lines '<(html|body|main|form|button|input)[ >]'; then
    ui_verify=true; reasons+=("What people see changed")
  fi
  if paths '(^|/|[._-])(auth|login|signup|session|cookies?|jwt|oauth|rbac|permissions?|billing|stripe|payments?|checkout|webhooks?|middleware|security|api|routes?|server|actions)([/._-]|$)|(^|/)(package\.json|package-lock\.json|pnpm-lock\.yaml|yarn\.lock|bun\.lockb?|requirements\.txt|pyproject\.toml|Dockerfile|firestore\.rules|vercel\.json)$' \
    || lines 'authorization|set-cookie|jwt|stripe|password|secret|api_?key|req(uest)?\.(params|body|query|json|formData)|searchParams|dangerouslySetInnerHTML|innerHTML|eval\(|child_process|subprocess|cors|row level security|create policy|use server|owner|(^|[^a-z])(role|admin|user_?id|customer_?id|tenant)'; then
    access=true; reasons+=("Touches logins, input, packages or who may see what")
  fi
  MONEY='([Pp]rice|[Rr]efund|[Cc]harge|[Ii]nvoice|[Dd]iscount|[Cc]oupon|[Bb]alance|[Pp]ayout|[Pp]ayment|[Bb]illing|[Cc]heckout|[Cc]ents|[Cc]ost|[Tt]otal|[Tt]ax)s?([^a-z]|$)'
  if printf '%s\n%s\n%s\n' "$APP" "$ADDED" "$REMOVED" | grep -E "(^|[^A-Za-z])$MONEY|[a-z](Price|Refund|Charge|Invoice|Discount|Coupon|Balance|Payout|Payment|Billing|Cents|Cost|Total|Tax)s?([^a-z]|$)" >/dev/null; then
    money=true; reasons+=("Touches prices or payments")
  fi
  if paths '(^|/)(migrations?|prisma|drizzle|supabase)/|\.sql$|(^|/)schema\.(ts|js|py|prisma|rb)$|(^|/)models?(/|\.py$)' \
    || lines '(drop|alter|create|truncate)[[:space:]]+(table|column|database)|delete[[:space:]]+from'; then
    data=true; risk=red; reasons+=("Changes how saved data is stored")
  fi
  if [ -n "$GONE" ]; then
    data=true; risk=red; reasons+=("Stored fields were removed or renamed: $GONE")
  elif [ -n "$NEW" ] && [ "$data" = false ]; then
    data=true
    reasons+=("New stored fields, which older records will not have: $NEW")
  fi
  if paths '(^|/|[._-])(auth|login|session|rbac|permissions?|billing|stripe|payments?|checkout)([/._-]|$)'; then
    risk=red; reasons+=("Changes login, permission or payment code")
  fi
  if [ "$data" = false ] && lines '\.(insert|upsert|update|delete|destroy|save|create|commit)(One|Many)?\(|writeFile|setItem\(|insert[[:space:]]+into|update[[:space:]]+[^[:space:]]+[[:space:]]+set[[:space:]]'; then
    data=true; reasons+=("Changes when or how data is saved")
  fi
fi
if [ -n "$HARNESS" ]; then
  code_review=true
  if [ "$risk" = green ]; then risk=amber; fi
  reasons+=("Changes the factory's own safety checks")
fi
if [ ${#reasons[@]} -eq 0 ]; then reasons+=("Nothing risky: only words, styling, comments, documents or tests"); fi

focus=()
if [ "$money" = true ]; then focus+=("money"); fi
if [ "$access" = true ]; then focus+=("access"); fi
if [ "$data" = true ]; then focus+=("saved data"); fi
if [ -n "$HARNESS" ]; then focus+=("safety checks"); fi
printf '{"risk_level":"%s","code_review":%s,"focus":%s,"ui_verify":%s,"changed_count":%s,"base_sha":"%s","reasons":%s}\n' \
  "$risk" "$code_review" "$(json_array ${focus[@]+"${focus[@]}"})" "$ui_verify" "$(count "$ALL")" "$BASE" "$(json_array "${reasons[@]}")"
