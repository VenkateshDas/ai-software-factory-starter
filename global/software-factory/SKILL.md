---
name: software-factory
description: Sets up the AI Software Factory in a codebase, new or existing, and explains how to use it. Use only when the user asks to set up, install, update, explain or remove the software factory.
---

# Software factory: quickstart

It adds rules, automatic checks and one tough review to **one project**. The user may not read code: use plain words and run the commands for them.

The kit is in the folder this prints: `cd -P "${CLAUDE_SKILL_DIR}/../.." && pwd`. Below, `KIT` means that folder.

**Already installed?** (`scripts/ship.sh` and `.claude/agents/reviewer.md` exist.) Go to "Use it", or update by running the installer again.

## Set it up
1. **Look first.** Read the README, how it is tested, `git status` and the branch. Unsaved work? Ask the user to save it or set it aside first.
2. **Show what would change:** `KIT/install.sh --dry-run <project>`. Say in two sentences what it adds: files in `.claude/`, `.codex/`, `.githooks/`, `.github/` and `scripts/`, a few lines in their own `AGENTS.md`, `CLAUDE.md` and settings, and a check before every push. Point out any `update` line for a file that was theirs. **Wait for a yes.**
3. **Install:** if the project already has history, `git switch -c setup/software-factory` first, so it can be thrown away. Then `KIT/install.sh <project>`. Help with each `[NEED]` line.
4. **Test the project as it is today:** `./scripts/verify.sh`.
   - `PASS`: good.
   - `PASS WITH GAPS`: say what cannot be checked. No tests? Suggest a first task: test the one thing that must never break.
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
| Ship it | "Ship it." The review runs now. Anything it proves is fixed first |
| Take it back | "Undo the last change." |
| Go live | "Can I launch this?" |

**A good first test:** ask for one small, real change, try it, then say "ship it" and see what the review finds.

## What to expect
- The main branch changes only when you say "ship it".
- With GitHub connected, shipping and undoing open a pull request, and you press Merge. Without it, both happen on this computer.
- The review adds a few minutes and does not find every bug.
- JavaScript, TypeScript, Python, Go and Rust projects are tested. Others get only the safety checks.

## Remove it
Not merged yet: switch back to the main branch, delete `setup/software-factory` after the user agrees, and run `git config --unset core.hooksPath`. Already merged: revert the setup commit as a normal change, then run the same command.
