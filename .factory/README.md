# .factory/ — Structured Handoff Contracts

Subagents never pass large code diffs or walls of prose through the Leader's chat history.
Every task creates a transient directory `.factory/runs/<task-id>/` (gitignored) with bounded files:

| File | Author | Consumer | Purpose |
| :--- | :--- | :--- | :--- |
| `00-map.md` | `@explorer` *(only >200 files)* | `@architect` | Max 40-line repo map |
| `01-spec.md` | `@architect` (or Leader for small tweaks) | `@builder`, `@code-reviewer`, `@verifier` | Max 150-line spec & acceptance criteria |
| `02-build.json` | `@builder` | Leader, reviewers | Branch, base/head SHAs, `verify_passed`, plain-English bullets |
| `02-debug.md` | `@debugger` *(only after 2 fails)* | `@builder` | Failed premise + evidence + minimal fix plan |
| `03-review.json` | `@code-reviewer` | Leader | `verdict`, max 5 `blockers[]`, `debt_items[]` |
| `03-security.json` | `@security-auditor` *(diff-triggered)* | Leader | `verdict`, `risk_level`, `plain_english_impact`, `reversible`, `blockers[]` |
| `03-migration.json` | `@data-migration-guard` *(diff-triggered)* | Leader | `verdict`, `data_loss_risk`, `reversible`, `safe_alternative`, `blockers[]` |
| `04-verify.json` | `@verifier` *(UI-triggered)* | Leader | `verdict`, `preview_url`, `console_errors`, `proof_artifacts[]` |

## Rules
1. Always pass **Git SHAs** (`base_sha..head_sha`), never pasted diffs.
2. Reviewers return machine-readable JSON (`"verdict": "PASS" | "FAIL"`).
3. Deliberate shortcuts are logged in `.factory/debt-ledger.md` (Ponytail pattern).
