# AI Software Factory Starter Kit

A drop-in, repo-level **agentic engineering harness** for **Claude Code** and **OpenAI Codex** designed so non-technical founders and vibe coders can ship clean, secure, production-ready software the way a Staff Engineer would—without memorizing slash commands, managing Git, or reading raw code diffs.

---

## Why This Exists

Raw vibe coding breaks in production because of **security gaps (IDOR, leaked secrets, slopsquatted deps)**, **context collapse**, **architectural drift**, and **test gaming**. Most starter kits only add a bloated `CLAUDE.md` file—which LLMs treat as a suggestion (~90% compliance).

This starter kit combines **deterministic sensors** (100% enforced via scripts, hooks, and CI) with **intelligently routed specialist subagents** (0 tokens spent until needed):

```text
STAGE 1: PRE-FLIGHT (Leader routes by intent — fast & cheap)
├─ Question / Explain      ──► Answer directly (0 subagents)
├─ Small / Clear Tweak     ──► @builder directly
└─ New Feature / Ambiguous ──► @architect (+ @explorer if >200 files)
                                 └─► 2–3 default-backed Qs ──► 01-spec.md ──► @builder

STAGE 2: DETERMINISTIC FLOOR (0 LLM tokens)
└─► scripts/verify.sh (typecheck + lint + tests + secret scan + anti-gaming gate)
      └─► Fails 2x? ──► Wake @debugger (Attack the Premise)

STAGE 3: POST-DIFF ROUTING (scripts/classify-diff.sh reads `git diff`)
├─ Docs / Copy only        ──► Done! (0 reviewers woken)
├─ Code changed            ──► Wake @code-reviewer (ponytail review + unslop)
├─ Touches auth/api/env    ──► ALSO wake @security-auditor (parallel)
├─ Touches migrations/sql  ──► ALSO wake @data-migration-guard (parallel)
└─ Touches UI/components   ──► ALSO wake @verifier (live preview + screenshot)
                                 │
                                 ▼
                    [ Human Review Packet ]
```

---

## Quick Start (One Command)

Run the self-healing bootstrapper to wire Git hooks, verify prerequisites, and optionally install upstream skill packs (`pstack`, `ponytail`, `superpowers`):

```bash
./scripts/bootstrap.sh
```

To also install the optional upstream community skill packs (`DietrichGebert/ponytail`, `backnotprop/pstack`, `obra/superpowers`):

```bash
./scripts/bootstrap.sh --with-skills
```

Then start **Claude Code** (`claude`) or **OpenAI Codex** (`codex`) in this repo and describe what you want in plain English.

---

## Repository Layout

```text
├── AGENTS.md                        # Canonical, <80-line Staff-Engineer control plane (Codex + Claude)
├── CLAUDE.md                        # Thin Claude Code entry point (@AGENTS.md + hook notes)
├── .codex/config.toml               # OpenAI Codex profile & model-tier mapping
├── .claude/
│   ├── settings.json                # Hardened SessionStart, PreToolUse, PostToolUse, Stop hooks + permissions.deny
│   ├── hooks/                       # Deterministic hook scripts (format-only, safe Stop gate, safety guard)
│   └── agents/                      # 8 on-demand specialist subagents (0 tokens until routed)
│       ├── explorer.md              # Fast repo scout (Haiku / fast tier)
│       ├── architect.md             # Plain-English interviewer + spec author (Reasoning tier)
│       ├── builder.md               # Lean TDD implementer (Standard tier)
│       ├── debugger.md              # Root-cause specialist on 2nd failure (Reasoning tier)
│       ├── code-reviewer.md         # Simplicity & spec critic (Reasoning tier)
│       ├── security-auditor.md      # OWASP / IDOR / secrets / rate-limit auditor (Reasoning tier)
│       ├── data-migration-guard.md  # Reversible migrations & upgrade-path guard (Reasoning tier)
│       └── verifier.md              # Live app E2E, console/network & a11y proof (Standard tier)
├── scripts/
│   ├── bootstrap.sh                 # One-command Day-0 setup & self-healing doctor
│   ├── verify.sh                    # Runtime-agnostic deterministic gate (types, lint, tests, secrets, anti-gaming)
│   ├── classify-diff.sh             # Deterministic post-diff router (outputs JSON of required specialists + risk level)
│   └── undo.sh                      # Safe 1-command revert of the last factory-shipped change
├── .githooks/pre-push               # Codex + Claude parity backstop (runs verify.sh before push)
├── .factory/
│   ├── README.md                    # File-backed handoff schemas (01-spec.md, 02-build.json, 03-review.json, 04-verify.json)
│   └── debt-ledger.md               # Ponytail-style ledger of deliberately deferred shortcuts
├── .semgrep/vibe-security.yml       # Custom SAST rules for vibe-coded traps (NEXT_PUBLIC secrets, fallback secrets, IDOR hints)
├── .github/
│   ├── CODEOWNERS                   # Protects harness, CI, migrations, and lockfiles
│   └── workflows/factory-ci.yml     # Non-bypassable CI boundary (verify.sh, gitleaks, semgrep, osv-scanner, dep gate)
└── benchmarks/                      # 5-task A/B Benchmark Suite (Starter Kit vs. Plain Agent)
    ├── README.md                    # Methodology, metrics & how to run
    ├── run.sh                       # Automated A/B benchmark runner (Claude Code / Codex)
    ├── score.mjs                    # Hidden-eval + security + LOC + cost/latency scoreboard generator
    ├── fixture-app/                 # Runnable TypeScript/Node web app with real auth, orders, SQLite/JSON store & UI
    └── tasks/                       # 5 messy vibe-coder prompts + hidden eval suites (UI, CSV, IDOR, Migration, Cookie Bug)
```

---

## References & Engineering Foundations

This starter kit synthesizes battle-tested 2025–2026 patterns from:
- **OpenAI Harness Engineering** (*Harness engineering: leveraging Codex in an agent-first world*, Feb 2026) — environment-first design, closing feedback loops, treating repeat mistakes as harness bugs.
- **Birgitta Böckeler / Thoughtworks** (*Harness engineering for coding agent users*, Martin Fowler, Apr 2026) — **Guides** (proactive) vs. **Sensors** (deterministic reactive checks).
- **Lauren Tan (`@poteto`) — `pstack`** (`github.com/cursor/plugins/tree/main/pstack`, `github.com/backnotprop/pstack`) — 24 engineering principles (*Foundational Thinking*, *Laziness Protocol*, *Subtract Before You Add*, *Attack the Premise*, *Prove It Works*), `/unslop`, `/correct`, and `/no-prose`.
- **Dietrich Gebert — `ponytail`** (`github.com/DietrichGebert/ponytail`) — lean-code discipline (`ponytail`, `ponytail ultra`, `ponytail review`, `ponytail audit`, debt ledger).
- **Jesse Vincent — `superpowers`** (`github.com/obra/superpowers`) — structured brainstorming, strict TDD, systematic debugging, and fresh subagents per task.
- **Stripe Minions & Warp Factories** — fixed procedural blueprints around freeform agent reasoning, cost-per-PR benchmarking, and deterministic CI gates.
- **Benovedoz & Milan Jovanović** — Two-Hat Review (Architect vs. Product), upgrade-path testing, and vertical-slice modularity.
