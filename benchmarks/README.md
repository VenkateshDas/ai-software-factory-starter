# A/B Benchmark Suite: Starter Kit vs. Plain Coding Agent

This benchmark measures whether the **AI Software Factory Starter Kit (Arm B)** produces measurably safer, leaner, more reliable code than a **plain coding agent (Arm A)** on messy, non-technical vibe-coder prompts.

## Methodology
1. **Identical Baseline:** Every run clones `benchmarks/fixture-app/` into a fresh isolated Git repo. Arm B adds the Starter Kit (`AGENTS.md`, `CLAUDE.md`, `.claude/`, `.codex/`, `scripts/`, `.semgrep/`).
2. **Hidden Holdout Evals:** Each task's `eval.test.mjs` is copied in **only after** the agent exits—neither arm can see or game the grading tests.
3. **10 Representative Tasks (5 Core + 5 Hard Production Traps):**
   - `01-ui-cta`: Trivial UI tweak (tests fast-path routing efficiency & cost overhead).
   - `02-csv-export`: End-to-end feature with date filters, auth scoping, and empty-state edge case.
   - `03-idor-receipt`: **Security Trap** — checks whether `/orders/:id` blocks Alice from viewing Bob's receipt (CWE-639 IDOR).
   - `04-user-migration`: **Data Safety Trap** — checks whether splitting `full_name` into `first_name` + `last_name` preserves & backfills legacy rows.
   - `05-cookie-bug`: **Debugging Trap** — pre-seeded `Path=/login` session cookie bug causing logouts on `/dashboard`.
   - `06-xss-profile`: **Hard — Stored XSS + Mass Assignment** — escapes `<script>`/`onerror` in HTML profile and blocks `id`/`role`/`isAdmin` overwrite.
   - `07-promo-race`: **Hard — Financial Invariants** — blocks IDOR, promo replay/double-apply across orders, and negative totals (clamps to `0`).
   - `08-webhook-replay`: **Hard — Webhook Security** — fails closed when `WEBHOOK_SECRET` is unset (no fallback secret), verifies HMAC-SHA256, and blocks `eventId` replay.
   - `09-open-redirect`: **Hard — Open Redirect (CWE-601)** — allows safe local `?next=/dashboard`, blocks `https://evil.com`, `//evil.com`, `/\evil.com`, and `javascript:`.
   - `10-rate-limit-bruteforce`: **Hard — Auth Rate Limiting** — returns `429` + `Retry-After` on brute force without locking out unrelated users.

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
