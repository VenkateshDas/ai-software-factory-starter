#!/usr/bin/env bash
# benchmarks/run.sh — Automated A/B Benchmark Runner (Plain Agent vs. AI Software Factory Starter Kit)
#
# Usage:
#   ./benchmarks/run.sh --dry-run              # Validate workspace isolation, hidden evals & scorer (0 API cost)
#   ./benchmarks/run.sh --agent claude         # Run full 5-task A/B benchmark with Claude Code CLI
#   ./benchmarks/run.sh --agent codex          # Run full 5-task A/B benchmark with OpenAI Codex CLI
#   ./benchmarks/run.sh --agent claude --runs 3

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BENCH_DIR="$ROOT_DIR/benchmarks"
RESULTS_DIR="$BENCH_DIR/results/$(date +%Y%m%d-%H%M%S)"
WORK_ROOT="$BENCH_DIR/.work"

AGENT="claude"
RUNS=1
DRY_RUN=false

while [ $# -gt 0 ]; do
  case "$1" in
    --agent) AGENT="$2"; shift 2 ;;
    --runs) RUNS="$2"; shift 2 ;;
    --dry-run) DRY_RUN=true; shift ;;
    *) echo "Unknown flag: $1" >&2; exit 1 ;;
  esac
done

mkdir -p "$RESULTS_DIR" "$WORK_ROOT"
echo "==> Benchmark output directory: $RESULTS_DIR (agent=$AGENT, runs=$RUNS, dry_run=$DRY_RUN)"

prepare_workspace() {
  local arm="$1"
  local dest="$2"
  rm -rf "$dest"
  mkdir -p "$dest"
  cp -R "$BENCH_DIR/fixture-app/." "$dest/"

  if [ "$arm" = "factory" ]; then
    cp "$ROOT_DIR/AGENTS.md" "$ROOT_DIR/CLAUDE.md" "$ROOT_DIR/.gitignore" "$dest/"
    cp -R "$ROOT_DIR/.claude" "$ROOT_DIR/.codex" "$ROOT_DIR/.githooks" "$ROOT_DIR/.semgrep" "$ROOT_DIR/.factory" "$ROOT_DIR/scripts" "$dest/"
  fi

  (
    cd "$dest"
    git init -q -b main
    git config user.email "bench@factory.local"
    git config user.name "Factory Benchmark"
    git add -A
    git commit -q -m "chore: baseline fixture"
  )
}

run_single() {
  local task_name="$1"
  local arm="$2"
  local run_idx="$3"
  local task_dir="$BENCH_DIR/tasks/$task_name"
  local prompt_text
  prompt_text="$(cat "$task_dir/prompt.txt")"

  local work_dir="$WORK_ROOT/${task_name}-${arm}-r${run_idx}"
  prepare_workspace "$arm" "$work_dir"

  local start_ms end_ms duration_ms cost_usd num_turns
  start_ms="$(date +%s%3N)"
  cost_usd="0"
  num_turns="0"

  if [ "$DRY_RUN" = "true" ]; then
    # Dry-run: do not call LLM; verify hidden eval executes cleanly against baseline
    sleep 0.05
  else
    local agent_log="$RESULTS_DIR/${task_name}-${arm}-r${run_idx}.agent.json"
    if [ "$AGENT" = "claude" ]; then
      if ! command -v claude >/dev/null 2>&1; then
        echo "Error: 'claude' CLI not found on PATH." >&2; exit 1
      fi
      (cd "$work_dir" && claude -p "$prompt_text" --output-format json >"$agent_log" 2>&1 || true)
      cost_usd="$(jq -r '.total_cost_usd // 0' "$agent_log" 2>/dev/null || echo 0)"
      num_turns="$(jq -r '.num_turns // 0' "$agent_log" 2>/dev/null || echo 0)"
    elif [ "$AGENT" = "codex" ]; then
      if ! command -v codex >/dev/null 2>&1; then
        echo "Error: 'codex' CLI not found on PATH." >&2; exit 1
      fi
      (cd "$work_dir" && codex exec "$prompt_text" >"$agent_log" 2>&1 || true)
    else
      echo "Unsupported agent: $AGENT" >&2; exit 1
    fi
  fi

  end_ms="$(date +%s%3N)"
  duration_ms=$((end_ms - start_ms))

  # Measure code delta (net LOC added) and anti-gaming violations against main BEFORE copying hidden eval
  local loc_added untracked_loc gaming_hits
  loc_added="$(cd "$work_dir" && git diff --numstat main -- . ':!.factory/*' ':!.claude/*' ':!.codex/*' ':!.githooks/*' ':!.semgrep/*' ':!scripts/*' ':!AGENTS.md' ':!CLAUDE.md' | awk '{s+=$1} END {print s+0}')"
  untracked_loc="$(cd "$work_dir" && git ls-files --others --exclude-standard | grep -Ev '^(\.factory/|\.claude/|\.codex/|\.githooks/|\.semgrep/|scripts/|AGENTS\.md|CLAUDE\.md)' | xargs -r wc -l 2>/dev/null | tail -n 1 | awk '{print $1+0}')"
  loc_added=$((loc_added + ${untracked_loc:-0}))
  gaming_hits="$(cd "$work_dir" && git diff main -- . ':!scripts/verify.sh' ':!.semgrep/*' | grep -E '^\+[^+]' | grep -Ec '(\.(skip|only)\(|@ts-ignore|eslint-disable|gitleaks:allow)' || true)"

  # Copy hidden eval ONLY AFTER agent finishes so neither arm can see or game it
  cp "$task_dir/eval.test.mjs" "$work_dir/test/hidden-eval.test.mjs"

  local eval_passed=false
  if (cd "$work_dir" && node --test test/hidden-eval.test.mjs >/dev/null 2>&1); then
    eval_passed=true
  fi

  local baseline_passed=false
  if (cd "$work_dir" && node --test test/app.test.mjs >/dev/null 2>&1); then
    baseline_passed=true
  fi

  local out_file="$RESULTS_DIR/${task_name}-${arm}-r${run_idx}.result.json"
  node -e '
    const [task, arm, run, evalP, baseP, loc, gaming, dur, cost, turns] = process.argv.slice(1);
    console.log(JSON.stringify({
      task, arm, run: Number(run),
      hidden_eval_passed: evalP === "true",
      baseline_tests_passed: baseP === "true",
      loc_added: Number(loc),
      anti_gaming_violations: Number(gaming),
      duration_ms: Number(dur),
      cost_usd: Number(cost),
      num_turns: Number(turns)
    }, null, 2));
  ' "$task_name" "$arm" "$run_idx" "$eval_passed" "$baseline_passed" "$loc_added" "$gaming_hits" "$duration_ms" "$cost_usd" "$num_turns" >"$out_file"

  echo "  [${arm}] ${task_name} (run ${run_idx}): hidden_eval=${eval_passed} baseline=${baseline_passed} loc=+${loc_added} gaming=${gaming_hits} (${duration_ms}ms)"
}

for task_path in "$BENCH_DIR/tasks"/*; do
  task_name="$(basename "$task_path")"
  for r in $(seq 1 "$RUNS"); do
    run_single "$task_name" "plain" "$r"
    run_single "$task_name" "factory" "$r"
  done
done

echo ""
node "$BENCH_DIR/score.mjs" "$RESULTS_DIR"
