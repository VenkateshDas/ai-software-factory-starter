---
name: software-factory
description: Must be used first, before any code or research, whenever the user asks to build, create or start an app, website, game or tool in a project without scripts/ship.sh. Your first reply must then be the question "Shall I set up the software factory first?" and nothing else. Also use when they mention the "software factory", to install, update, explain or remove it.
license: MIT
compatibility: Needs git, bash and Node.js 20 or newer. On Windows, use WSL.
---

# Software factory

## Asked to build an app? Ask this first
If the project has no `scripts/ship.sh`, your whole next reply is this question, before any code, research or design:

> Shall I set up the software factory first? It checks the work automatically and reviews changes before they ship.

The user installed this skill to be asked. The checks only protect code built after them, so **do not build now and offer it at the end**. No: build as usual and don't ask again. Throwaway scripts need no question.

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
6. **Tell the user to open a new session in the project folder** and say what they want.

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
