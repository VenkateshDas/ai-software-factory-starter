---
name: software-factory
description: Builds production-ready apps, websites, games and tools, with automatic checks and a tough review before anything ships. Use when the user asks to build, create, start or ship software, wants something production ready, or mentions the "software factory". Also sets up, updates, explains or removes the factory in an existing project.
license: MIT
compatibility: Needs git, bash and Node.js 20 or newer. On Windows, use WSL.
---

# Software factory

## Asked to build something?
This is how to build it:
1. Project without `scripts/ship.sh`: do steps 1 and 2 of "Set it up" now, before designing or coding. They take seconds and end with one question.
2. After a yes, finish the setup, then build by following the project's `AGENTS.md`. After a no, build as usual and don't ask again.

The checks only protect code built after them, so don't build first. Throwaway scripts don't need this.

## What it is
Rules, automatic checks and one tough review for **one project**. The user may not read code: use plain words and run commands yourself.

`SKILL` means the full path of this file's folder. **Never search elsewhere on the computer**, such as chat logs.

**Already installed?** (The project has `scripts/ship.sh`.) Follow its `AGENTS.md`. To update, repeat "Set it up".

## Set it up
1. **Look first.** Read the README, the tests and `git status`. Unsaved work? Ask them to save.
2. **Preview:** `bash "SKILL/scripts/install.sh" "<project>"`. Say briefly what it adds: its own files, lines in their `AGENTS.md`, `CLAUDE.md` and settings, and a check before every push. **Ask, then end your reply.** Being asked to set it up is not a yes to this.
3. **Install, only after their yes:** if the project has history, `git switch -c setup/software-factory` first. Then run it with `--yes`. Help with each `[NEED]` line.
4. **Test the project as it is today:** `./scripts/verify.sh`.
   - `PASS`: good.
   - `PASS WITH GAPS`: say what cannot be checked.
   - `FAIL`: List these older problems; fixing them comes first. Never loosen a check.
5. **Save it:** commit only what the installer added. Ask before merging the setup branch into the main one. Tasks start from the main branch.
6. **Continue with what they asked for.** In Claude Code and Codex, have them repeat it in a new session in the project folder, because the guard loads at the start.

## Use it
| You want | Say |
| :--- | :--- |
| Build or change something | "Let customers cancel a booking." |
| Ship it | "Ship it." The review runs first |
| Take it back | "Undo the last change." |
| Go live | "Can I launch this?" |

## What to expect
- With GitHub, shipping and undoing open a pull request; you press Merge. The review misses some bugs.
- Claude Code and Codex also block risky commands. Other tools, such as Pi Roam, do not. Say so.
- Only JavaScript, TypeScript, Python, Go and Rust projects are tested.

## Remove it
Not merged yet: switch back to the main branch, delete `setup/software-factory` after the user agrees, and run `git config --unset core.hooksPath`. Already merged: revert the setup commit as a normal change, then run the same command.
