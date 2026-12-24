---
name: rescue
description: Calm, step-by-step help when something is broken. Use when the user says it's broken, down, showing an error, stopped working, lost data, leaked a key, or has an unexpected bill.
---

# Rescue

First reply: one calm sentence, then the single most useful question or action. Never blame.

## 1. How bad is it?
| Situation | First move |
| :--- | :--- |
| **A key or password leaked** | The user replaces it in that service's dashboard **now**, then checks recent usage. Deleting it from the code is not enough. |
| **People can see others' data** | Take that feature or the site offline first. Keep the logs. If real people are affected there may be legal duties to tell them: say so. |
| **Data is missing** | Stop anything that writes to the database. Find the newest backup before trying any fix. Never run a "repair" on the only copy. |
| **Surprise bill** | The user pauses the key or sets a cap in the dashboard, then we find the cause. |
| **Live site broken after a release** | Go back first, understand later: the host's rollback button, or `./scripts/undo.sh --dry-run`, then `./scripts/undo.sh` once the user agrees. |
| **Broken only on this computer** | No rush. Go to step 2. |

## 2. Find the cause
Start a task, make it fail in front of you, and find the cause before changing anything. After two failed fixes, use the `root-cause` skill.

## 3. Fix and prove it
Write a test that fails because of this bug, fix the cause, and show the user the original steps now working.

## 4. Stop it happening again
Tell the user in 3 sentences: what happened, what fixed it, what now prevents it. If a check could have caught it, use the `correct-harness` skill.
