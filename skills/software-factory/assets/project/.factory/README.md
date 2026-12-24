# .factory/ — Working notes between agents

`./scripts/start-task.sh` creates `.factory/runs/<task-id>/` (not saved to git). Agents pass file paths, not walls of text.

| File | Written by | Used by |
| :--- | :--- | :--- |
| `00-meta.json` | `start-task.sh` | everyone |
| `01-goal.md` | main agent: your own words, plus what it decided for you | `@reviewer` |
| `03-review.json` | `@reviewer`, before shipping. Saved by a hook in Claude Code, by the main agent in Codex | `ship.sh` |
| `proof/` | `verify-app` skill | you |

`.factory/runs/last-verify.json` holds the latest result of `verify.sh`.

`ship.sh` reads three fields from the review: `verdict` must be `PASS`, `proven_losses` must be `[]`, and `reviewed_sha` must be a commit after which no code changed.

Saved to git: `debt-ledger.md` (shortcuts taken on purpose) and, if you create it, `test-removal-approved` (one test file path per line that you allow to lose tests).
