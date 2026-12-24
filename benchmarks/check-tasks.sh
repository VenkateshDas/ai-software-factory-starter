#!/usr/bin/env bash
# benchmarks/check-tasks.sh — Proves the harder tasks are fair. No AI, no cost.
#   solution.patch  a correct answer: must pass every hidden check
#   quickfix.patch  a plausible shortcut: must pass the first check, then fail at least one other
set -euo pipefail
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT

check() { # check <task-dir> <kind> <jq rule>
  local name dir grade
  name="$(basename "$1")"; dir="$WORK/$name-$2"
  cp -R "$BENCH_DIR/$(cat "$1/fixture" 2>/dev/null || echo fixture-app)" "$dir"
  # Its own repository, or git would treat an enclosing one as the place to patch.
  git -C "$dir" init -q && git -C "$dir" apply "$1/$2.patch"
  grade="$("$BENCH_DIR/grade.sh" "$dir" "$1")"
  if jq -e "$3" <<<"$grade" >/dev/null; then echo "ok   $name $2 $(jq -r '"\(.checks_passed)/\(.checks_total)"' <<<"$grade")"
  else echo "FAIL $name $2 $grade"; fi
}

for task in "$BENCH_DIR"/tasks/*/; do
  task="${task%/}"
  [ -f "$task/solution.patch" ] || continue
  { check "$task" solution '.hidden_eval_passed and .baseline_tests_passed'
    check "$task" quickfix '(.hidden_eval_passed | not) and .first_check_passed and .baseline_tests_passed'
  } > "$WORK/$(basename "$task").out" 2>&1 &
done
wait
cat "$WORK"/*.out
[ "$(grep -c '^ok ' <(cat "$WORK"/*.out))" -eq $((2 * $(ls "$BENCH_DIR"/tasks/*/solution.patch | wc -l))) ] || { echo "TASK CHECK FAILED" >&2; exit 1; }
echo "Tasks OK."
