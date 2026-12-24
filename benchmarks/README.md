# A/B Benchmark Suite: Starter Kit vs. Plain Coding Agent

This benchmark measures whether the **AI Software Factory Starter Kit (Arm B)** produces safer, leaner, more reliable code than a **plain coding agent (Arm A)** on messy, non-technical vibe-coder prompts.

## Methodology
1. **Identical Baseline:** Every run copies the task's app (`fixture-app/`, or the larger `fixture-salon/`) into a fresh isolated Git repo. Arm B then runs the real `install.sh`. Workspaces live in a temporary folder outside this repo, so the plain arm cannot pick up the kit's `CLAUDE.md`.
2. **Hidden Holdout Evals:** Each task's `eval.test.mjs` is run on a copy of the work, **only after** the agent exits, so neither arm can see or game the grading tests.
3. **Tasks 01–10: small app, one clear request each.** In a pilot of tasks 02–04 (one run each) both arms passed all three, so these are too easy to show a difference.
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
4. **Tasks 11–16: a multi-salon booking app, asked the way a founder would.** The request leaves out what a senior engineer would think of. The rules needed to work it out are in the app's own README or are plain good sense.

   | Task | What the founder asks | What is easy to miss |
   | :--- | :--- | :--- |
   | `11-cancel-refund` | Let customers cancel | Double refunds on a double click, bookings that already started, telling the customer |
   | `12-invite-team` | Invite staff by email | One-use links, taking over existing accounts, leaking the link in the reply |
   | `13-many-phones` | Save several phone numbers | Old saved data, and the texts and export that still read the old field |
   | `14-discounts-in-steps` | Three requests in a row | Simultaneous use, refunding what was really paid, giving the code back |
   | `15-double-booking` | "It happened again, fix it" | Two separate causes, and charging the person who missed out |
   | `16-wrong-day` | "The report is wrong" | Summer time, other time zones, the same bug in the staff schedule |

   Each hidden test has 7–13 named checks, so the scoreboard shows *what* was missed, not only pass or fail.
5. **Tasks are tested too.** Tasks 11–16 include a correct `solution.patch`, which must pass everything, and a plausible `quickfix.patch`, which must do the obvious part and still fail. `check-tasks.sh` proves both, and `--dry-run` runs it.

The answers are in this public repo, so an agent that has seen it, or that searches the web for it, could know them.

## Running the Benchmark
```bash
# 1. Validate the harness, fixture app, hidden evals, and scorer locally (0 API cost)
./benchmarks/run.sh --dry-run

# 2. Run only the harder tasks once: 12 agent runs
./benchmarks/run.sh --tasks hard

# 3. Run the full A/B benchmark against Claude Code (recommended: 3 runs per task)
./benchmarks/run.sh --agent claude --runs 3

# 4. Run against OpenAI Codex CLI
./benchmarks/run.sh --agent codex --runs 3
```

Real runs use your own plan or API credit, and `--runs 3` means 96 agent runs. Agents run with Bash allowed and no prompts, so use a machine or container you are comfortable with. `FACTORY_AUTO=1` tells the kit nobody can answer questions.

**No results are published yet.** Until a full run is, treat any claim that the kit beats a plain agent as unproven.

Results and `scoreboard.md` are written to `benchmarks/results/<timestamp>/`.
