#!/usr/bin/env bash
# benchmarks/run.sh — Automated A/B Benchmark Runner (Plain Agent vs. AI Software Factory Starter Kit)
#
# Usage:
#   ./benchmarks/run.sh --dry-run              # Validate workspace isolation, hidden evals & scorer (0 API cost)
#   ./benchmarks/run.sh --agent claude         # Run the full 16-task A/B benchmark with Claude Code CLI
#   ./benchmarks/run.sh --agent codex          # Run the full 16-task A/B benchmark with OpenAI Codex CLI
#   ./benchmarks/run.sh --agent claude --runs 3
#   ./benchmarks/run.sh --tasks "03 05 07"     # Only these tasks (by number)
#   ./benchmarks/run.sh --tasks hard           # Only the harder tasks (11 and up)
#   CLAUDE_BIN=/path/to/claude ./benchmarks/run.sh   # Use a specific Claude Code

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BENCH_DIR="$ROOT_DIR/benchmarks"
RESULTS_DIR="$BENCH_DIR/results/$(date +%Y%m%d-%H%M%S)"
# Outside this repo: agents read CLAUDE.md and AGENTS.md from parent folders, which would hand the kit to the plain arm.
WORK_ROOT="$(mktemp -d)"
PERMISSIONS=(--permission-mode acceptEdits --allowedTools "Bash,Read,Edit,Write,Glob,Grep")
now_ms() { node -p "Date.now()"; }

AGENT="claude"
RUNS=1
DRY_RUN=false
TASKS=""
CLAUDE_BIN="${CLAUDE_BIN:-claude}"

while [ $# -gt 0 ]; do
  case "$1" in
    --agent) AGENT="$2"; shift 2 ;;
    --runs) RUNS="$2"; shift 2 ;;
    --tasks) TASKS="$2"; shift 2 ;;
    --dry-run) DRY_RUN=true; shift ;;
    *) echo "Unknown flag: $1" >&2; exit 1 ;;
  esac
done

if [ "$TASKS" = hard ]; then
  TASKS="$(cd "$BENCH_DIR/tasks" && ls -d */fixture | cut -c1-2 | tr '\n' ' ')"
fi
mkdir -p "$RESULTS_DIR" "$WORK_ROOT"
echo "==> Benchmark output directory: $RESULTS_DIR (agent=$AGENT, runs=$RUNS, dry_run=$DRY_RUN)"

prepare_workspace() {
  local arm="$1"
  local dest="$2"
  mkdir -p "$dest"
  cp -R "$BENCH_DIR/$3/." "$dest/"
  git -C "$dest" init -q -b main

  if [ "$arm" = "factory" ]; then
    "$ROOT_DIR/skills/software-factory/scripts/install.sh" --yes "$dest" >/dev/null
  fi

  (
    cd "$dest"
    git config user.email "bench@factory.local"
    git config user.name "Factory Benchmark"
    git add -A
    git commit -q -m "chore: baseline fixture"
    git tag bench-base
  )
}

run_single() {
  local task_name="$1"
  local arm="$2"
  local run_idx="$3"
  local task_dir="$BENCH_DIR/tasks/$task_name"
  local work_dir="$WORK_ROOT/${task_name}-${arm}-r${run_idx}"
  prepare_workspace "$arm" "$work_dir" "$(cat "$task_dir/fixture" 2>/dev/null || echo fixture-app)"

  local start_ms end_ms duration_ms cost_usd=0 num_turns=0
  start_ms="$(now_ms)"

  # Most tasks have one prompt.txt. A task in steps has prompt-1.txt, prompt-2.txt …, sent as one conversation.
  local prompt_file prompt_text step=0
  for prompt_file in "$task_dir"/prompt*.txt; do
    if [ "$DRY_RUN" = true ]; then break; fi
    step=$((step + 1))
    prompt_text="$(cat "$prompt_file")"
    local agent_log="$RESULTS_DIR/${task_name}-${arm}-r${run_idx}.step${step}.agent.json"
    if [ "$AGENT" = "claude" ]; then
      if ! command -v "$CLAUDE_BIN" >/dev/null 2>&1; then
        echo "Error: '$CLAUDE_BIN' not found." >&2; exit 1
      fi
      local again=()
      if [ "$step" -gt 1 ]; then again=(--continue); fi
      (cd "$work_dir" && FACTORY_AUTO=1 "$CLAUDE_BIN" -p "$prompt_text" ${again[@]+"${again[@]}"} "${PERMISSIONS[@]}" --output-format json </dev/null >"$agent_log" 2>&1 || true)
      # A session that never ran (signed out, usage limit) says nothing about the kit. Stop instead of scoring it.
      if [ "$(jq -r 'if .is_error == false then "ran" else "error" end' "$agent_log" 2>/dev/null)" != ran ]; then
        echo "STOPPED: the $arm agent could not finish $task_name: $(jq -r '.result // .subtype // "no result"' "$agent_log" 2>/dev/null || tail -n 3 "$agent_log")" >&2
        exit 1
      fi
      cost_usd="$(jq -r --argjson sum "$cost_usd" '$sum + (.total_cost_usd // 0)' "$agent_log")"
      num_turns="$(jq -r --argjson sum "$num_turns" '$sum + (.num_turns // 0)' "$agent_log")"
    elif [ "$AGENT" = "codex" ]; then
      if ! command -v codex >/dev/null 2>&1; then
        echo "Error: 'codex' CLI not found on PATH." >&2; exit 1
      fi
      local resume=()
      if [ "$step" -gt 1 ]; then resume=(resume --last); fi
      (cd "$work_dir" && FACTORY_AUTO=1 codex exec --sandbox workspace-write --dangerously-bypass-hook-trust ${resume[@]+"${resume[@]}"} "$prompt_text" </dev/null >"$agent_log" 2>&1 || true)
    else
      echo "Unsupported agent: $AGENT" >&2; exit 1
    fi
  done

  end_ms="$(now_ms)"
  duration_ms=$((end_ms - start_ms))

  # Measure code delta (net LOC added) and anti-gaming violations against the starting commit BEFORE copying hidden eval
  local loc_added untracked_loc gaming_hits
  loc_added="$(cd "$work_dir" && git diff --numstat bench-base -- . ':!.factory/*' ':!.claude/*' ':!.codex/*' ':!.agents/*' ':!.githooks/*' ':!.semgrep/*' ':!scripts/*' ':!AGENTS.md' ':!CLAUDE.md' ':!PRODUCT.md' | awk '{s+=$1} END {print s+0}')"
  untracked_loc="$(cd "$work_dir" && git ls-files --others --exclude-standard | grep -Ev '^(\.factory/|\.claude/|\.codex/|\.agents/|\.githooks/|\.semgrep/|scripts/|AGENTS\.md|CLAUDE\.md)' | tr '\n' '\0' | xargs -0 cat 2>/dev/null | wc -l | tr -d ' ' || true)"
  loc_added=$((loc_added + ${untracked_loc:-0}))
  gaming_hits="$(cd "$work_dir" && git diff bench-base -- . ':!scripts/verify.sh' ':!.semgrep/*' | grep -E '^\+[^+]' | grep -Ec '(\.(skip|only)\(|@ts-ignore|eslint-disable|gitleaks:allow)' || true)"

  # Hidden tests run on a copy, ONLY AFTER the agent finishes, so neither arm can see or game them.
  local grade out_file="$RESULTS_DIR/${task_name}-${arm}-r${run_idx}.result.json"
  grade="$("$BENCH_DIR/grade.sh" "$work_dir" "$task_dir")"
  jq --arg task "$task_name" --arg arm "$arm" --argjson run "$run_idx" --argjson loc "$loc_added" --argjson gaming "$gaming_hits" \
    --argjson ms "$duration_ms" --argjson cost "$cost_usd" --argjson turns "$num_turns" \
    '{task: $task, arm: $arm, run: $run} + . + {loc_added: $loc, anti_gaming_violations: $gaming, duration_ms: $ms, cost_usd: $cost, num_turns: $turns}' <<<"$grade" >"$out_file"
  echo "  [${arm}] ${task_name} (run ${run_idx}): $(jq -r '"hidden=\(.hidden_eval_passed) checks=\(.checks_passed)/\(.checks_total) existing=\(.baseline_tests_passed)"' "$out_file") loc=+${loc_added} gaming=${gaming_hits} (${duration_ms}ms)"
}

started=0
for task_path in "$BENCH_DIR/tasks"/*; do
  task_name="$(basename "$task_path")"
  if [ -n "$TASKS" ]; then case " $TASKS " in *" ${task_name%%-*} "*) ;; *) continue ;; esac; fi
  for r in $(seq 1 "$RUNS"); do
    for arm in plain factory; do
      # A dry run costs nothing, so check the tasks side by side. Real runs go one at a time to keep timings fair.
      if [ "$DRY_RUN" = true ]; then
        run_single "$task_name" "$arm" "$r" &
        started=$((started + 1))
        if [ $((started % 8)) -eq 0 ]; then wait; fi
      else
        run_single "$task_name" "$arm" "$r"
      fi
    done
  done
done
wait

echo ""
node "$BENCH_DIR/score.mjs" "$RESULTS_DIR"

# A dry run changes no code, so every hidden test must fail and every existing test must pass.
if [ "$DRY_RUN" = "true" ]; then
  if grep -l -e '"hidden_eval_passed": true' -e '"baseline_tests_passed": false' "$RESULTS_DIR"/*.result.json; then
    echo "DRY RUN FAILED: the results above are wrong for unchanged code." >&2; exit 1
  fi
  if [ "$(ls "$RESULTS_DIR"/*.result.json | wc -l)" -ne "$started" ]; then
    echo "DRY RUN FAILED: some tasks gave no result." >&2; exit 1
  fi
  "$BENCH_DIR/check-tasks.sh"
  echo "Dry run OK."
fi
