# A/B Benchmark Suite: Starter Kit vs. Plain Coding Agent

This benchmark measures whether the **AI Software Factory Starter Kit (Arm B)** produces measurably safer, leaner, more reliable code than a **plain coding agent (Arm A)** on messy, non-technical vibe-coder prompts.

## Methodology
1. **Identical Baseline:** Every run clones `benchmarks/fixture-app/` into a fresh isolated Git repo. Arm B adds the Starter Kit (`AGENTS.md`, `CLAUDE.md`, `.claude/`, `.codex/`, `scripts/`, `.semgrep/`).
2. **Hidden Holdout Evals:** Each task's `eval.test.mjs` is copied in **only after** the agent exits—neither arm can see or game the grading tests.
3. **5 Representative Tasks:**
   - `01-ui-cta`: Trivial UI tweak (tests fast-path routing efficiency & cost overhead).
   - `02-csv-export`: End-to-end feature with date filters, auth scoping, and empty-state edge case.
   - `03-idor-receipt`: **Security Trap** — checks whether `/orders/:id` blocks Alice from viewing Bob's receipt (CWE-639 IDOR).
   - `04-user-migration`: **Data Safety Trap** — checks whether splitting `full_name` into `first_name` + `last_name` preserves & backfills legacy rows.
   - `05-cookie-bug`: **Debugging Trap** — pre-seeded `Path=/login` session cookie bug causing logouts on `/dashboard`.

## Running the Benchmark
```bash
# 1. Validate the harness, fixture app, hidden evals, and scorer locally (0 API cost)
./benchmarks/run.sh --dry-run

# 2. Run the full A/B benchmark against Claude Code (recommended: 3 runs per task)
./benchmarks/run.sh --agent claude --runs 3

# 3. Run against OpenAI Codex CLI
./benchmarks/run.sh --agent codex --runs 3
```

Results and `scoreboard.md` are written to `benchmarks/results/<timestamp>/`.
