---
name: software-factory
description: Use when the user mentions the "software factory", for example "set up the software factory here". Installs, updates, explains or removes the AI Software Factory in a codebase. Read this first instead of searching for what it means.
license: MIT
compatibility: Needs git, bash and Node.js 20 or newer. On Windows, use WSL.
---

# Software factory

It adds rules, automatic checks and one tough review to **one project**. The user may not read code: use plain words and run the commands for them.

`SKILL` below means the full path of the folder this file is in. Everything you need is there or in the project. **Never search elsewhere on the computer**, such as chat logs.

**Already installed?** (`scripts/ship.sh` and `.claude/agents/reviewer.md` exist in the project.) Go to "Use it". To update, repeat "Set it up".

## Set it up
1. **Look first.** Read the README, how it is tested, `git status` and the branch. Unsaved work? Ask them to save it.
2. **Show what would change:** `bash "SKILL/scripts/install.sh" --dry-run "<project>"`. Say briefly what it adds: its own files, lines in their `AGENTS.md`, `CLAUDE.md` and settings, and a check before every push. **Wait for a yes.**
3. **Install:** if the project already has history, `git switch -c setup/software-factory` first, so it can be thrown away. Then the same command without `--dry-run`. Help with each `[NEED]` line.
4. **Test the project as it is today:** `./scripts/verify.sh`.
   - `PASS`: good.
   - `PASS WITH GAPS`: say what cannot be checked. No tests? Suggest adding one for the thing that must never break.
   - `FAIL`: these problems were there before. List them. Fixing them is the first task, because the agent is stopped while checks fail. Never loosen a check.
5. **Save it:** commit only what the installer added. Ask before merging the setup branch into the main one. Tasks start from the main branch, so the kit works fully only after that.
6. **Tell the user to open a new session in the project folder.** The guard, the reviewer and the rules load when a session starts.

## Use it
| You want | Say |
| :--- | :--- |
| Get to know an existing app | "Get to know this project." |
| Start something new | "I want to build …" |
| Change something | "Let customers cancel a booking." |
| Fix something | "It's broken: when I click Save, nothing happens." |
| Ship it | "Ship it." The review runs first |
| Take it back | "Undo the last change." |
| Go live | "Can I launch this?" |

## What to expect
- Main changes only when you say "ship it".
- With GitHub, shipping and undoing open a pull request; you press Merge.
- The review adds a few minutes and does not find every bug.
- Claude Code and Codex also block risky commands as they happen. Other tools, such as Pi Roam, do not. Say so.
- Only JavaScript, TypeScript, Python, Go and Rust projects are tested.

## Remove it
Not merged yet: switch back to the main branch, delete `setup/software-factory` after the user agrees, and run `git config --unset core.hooksPath`. Already merged: revert the setup commit as a normal change, then run the same command.
