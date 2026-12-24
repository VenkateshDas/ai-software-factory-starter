#!/usr/bin/env bash
# benchmarks/grade.sh <project-dir> <task-dir> — Scores finished work on a throwaway copy. Prints one JSON line.
set -euo pipefail
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FIXTURE="$BENCH_DIR/$(cat "$2/fixture" 2>/dev/null || echo fixture-app)"
COPY="$(mktemp -d)"; trap 'rm -rf "$COPY"' EXIT
cp -R "$1/." "$COPY/"
mkdir -p "$COPY/test"

# Use our own tests and helpers, so edits to the project's tests cannot change the score.
cp "$2/eval.test.mjs" "$COPY/test/hidden-eval.test.mjs"
sed 's#\./helpers\.mjs#./hidden-helpers.mjs#' "$FIXTURE/test/app.test.mjs" > "$COPY/test/hidden-base.test.mjs"
if [ -f "$FIXTURE/test/helpers.mjs" ]; then cp "$FIXTURE/test/helpers.mjs" "$COPY/test/hidden-helpers.mjs"; fi

cd "$COPY"
tap() { node --test --test-reporter=tap --test-timeout=30000 "test/$1" 2>/dev/null || true; }
tap hidden-eval.test.mjs > hidden.tap
tap hidden-base.test.mjs > base.tap
node -e '
  const read = (f) => require("fs").readFileSync(f, "utf8");
  const count = (text, key) => Number(new RegExp(`^# ${key} (\\d+)`, "m").exec(text)?.[1] ?? 0);
  const [hidden, base] = [read("hidden.tap"), read("base.tap")];
  const all = (t) => count(t, "tests") > 0 && count(t, "pass") === count(t, "tests");
  console.log(JSON.stringify({
    hidden_eval_passed: all(hidden),
    baseline_tests_passed: all(base),
    checks_passed: count(hidden, "pass"),
    checks_total: count(hidden, "tests"),
    first_check_passed: /^(not )?ok 1\b/m.exec(hidden)?.[0] === "ok 1",
    failed_checks: [...hidden.matchAll(/^not ok \d+ - (.*)$/gm)].map((m) => m[1])
  }));'
