# .factory/ — Working notes between agents

`./scripts/start-task.sh` creates `.factory/runs/<task-id>/` (not saved to git). Agents pass file paths, not walls of text.

| File | Written from | Used by |
| :--- | :--- | :--- |
| `00-meta.json` | `start-task.sh` | everyone |
| `00-map.md` | `@explorer`, large projects only | `@architect` |
| `01-spec.md` | `@architect`, after the user answered | everyone |
| `02-build.json` | `@builder` | lead |
| `02-debug.md` | `@debugger`, after 2 failures | `@builder` |
| `03-review.json` | `@reviewer` | `ship.sh` |
| `03-migration.json` | `@data-migration-guard` | `ship.sh` |
| `04-verify.json` + `proof/` | `@verifier` | `ship.sh`, user |

`.factory/runs/last-verify.json` holds the latest result of `verify.sh`.

`ship.sh` reads two fields from each required report: `verdict` must be `PASS`, and `reviewed_sha` must be a commit after which no code changed.

Saved to git: `debt-ledger.md` (shortcuts taken on purpose) and, if you create it, `test-removal-approved` (one test file path per line that you allow to lose tests).
