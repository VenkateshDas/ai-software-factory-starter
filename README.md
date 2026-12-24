# AI Software Factory Starter Kit

**Build real software by describing it, with checks that run whether or not the AI remembers them.**

For founders and makers who use **Claude Code** or **OpenAI Codex** and don't read code. You say what you want in plain English. The agent builds it, scripts check it, and one tough independent review tries to break it before it ships.

New to this? Read **[the guide for people who don't code](docs/GUIDE.md)**.

## Start

You need [Git](https://git-scm.com), [Node.js 20 or newer](https://nodejs.org), and [Claude Code](https://claude.com/claude-code) or [Codex](https://developers.openai.com/codex).

**1. Get the kit** (once):

```bash
git clone https://github.com/VenkateshDas/ai-software-factory-starter.git ~/ai-software-factory
```

**2. Teach Claude Code about it** (once), and Pi Roam if you have it. This changes none of your projects:

```bash
~/ai-software-factory/install.sh --global
```

**3. Open a session in any project**, new or existing, and say:

> Set up the software factory here.

It shows what it would add, waits for your yes, then checks the project as it is today. Afterwards open a new session there and say what you want. The [quickstart](global/software-factory/SKILL.md) has the full steps.

### Or by hand, also for Codex

```bash
mkdir -p ~/my-app && ~/ai-software-factory/install.sh ~/my-app
```

It never replaces your own files. Add `--dry-run` to see what it would do. It ends with a health check that tells you what is missing.

Then open your agent in that folder and say:

> I want to build …

In Codex, trust the project and approve the hooks once with `/hooks`. Without that, the live guardrails are off and only the check before pushing remains.

## What happens when you ask for something

```text
You:  "Let customers cancel a booking"
  │
  ├─ Ask      Only what matters: up to 3 plain questions, each with a recommended answer
  ├─ Build    On a separate branch, tests first
  ├─ Check    verify.sh: tests, types, secrets, database locks      ← a script decides
  ├─ Show     What to try, what changed, the risk, what wasn't checked
  │
You:  "Ship it"
  ├─ Review   One independent agent tries to lose money, leak data   ← skipped only for wording,
  │           or lose saved data. What it proves gets fixed first.      styling and tests
  └─ Ship     ship.sh refuses a missing, failed or outdated review, and any proven loss
  │
You:  "Undo that"  → undo.sh takes back the whole feature
```

## What is enforced, and what is not

| Enforced by scripts | Where |
| :--- | :--- |
| The agent can't finish while tests, types or lint fail (3 tries, then it must tell you) | Stop hook |
| Tests can't be deleted, skipped or silenced without your approval | `verify.sh` |
| Common secret keys, `.env` files, and private keys named to reach the browser are caught | `verify.sh` |
| Supabase tables without Row Level Security are refused | `verify.sh` |
| Force-push, wiping folders or databases, printing secrets and `curl \| bash` are blocked, in the forms people usually type | Command guard |
| Every app change needs the review, except wording, styling, comments, documents and tests | `classify-diff.sh` |
| App changes reach the main branch on GitHub only through `ship.sh` or `undo.sh` | Push check |
| That review must cover the exact code being shipped | `ship.sh` |
| A proven way to lose money, private data or saved data blocks shipping, even if it was there before | `ship.sh` |
| Invented npm packages are refused before they are installed, and again on GitHub; very new or unused ones are flagged | Command guard, `check-deps.mjs` |
| Things that could **not** be checked are reported, not hidden | `PASS WITH GAPS` |

| Not guaranteed |
| :--- |
| That an AI review finds every bug. It won't. |
| That an agent cannot get around these checks. They catch accidents and shortcuts by matching text. An agent that set out to cheat could. For a hard stop, use GitHub's own rules (below). |
| In Codex, that the review was written down faithfully. Claude Code saves the reviewer's answer directly; in Codex the main agent saves it. `ship.sh` records which one happened. |
| Senior-engineer judgment. For health, financial or children's data, [hire a human](docs/GUIDE.md#hire-a-human-when). |

## Skills

| Say something like | Skill |
| :--- | :--- |
| "I want to build…" | `start-here`: idea → brief → first working version |
| "Can I launch this?" | `launch-check`: go or no-go, with proof |
| "It's broken" | `rescue`: limit the damage, find the cause, prevent a repeat |
| "Does it really work?" | `verify-app`: uses the app in a browser, saves screenshots |
| "It keeps making this mistake" | `correct-harness`: turns the mistake into an automatic check |

## One agent, one job

Your main agent builds. The only extra agent is the `reviewer`, and it runs once, when you say "ship it", unless only wording, styling or tests changed. It works in a throwaway copy: it makes saves fail, clicks twice, signs in as someone else and loads old records. It reports only what it could prove.

Earlier versions also had planning, building and debugging agents. We cut them after [measuring](#does-it-help): they took longer and the code was no better.

## Inside

```text
AGENTS.md            The rules both tools read
PRODUCT.md           Your product's memory (created by start-here)
global/              The skill that sets the kit up in any project
install.sh           Adds or updates the kit in a project
scripts/             bootstrap · start-task · verify · prove-tests · classify-diff · check-deps · ship · undo · sync-codex
.claude/             The reviewer, skills, hooks, permissions
.codex/  .agents/    The same for Codex. Agents are generated by scripts/sync-codex.sh
.githooks/           Runs the checks before anything is pushed
.github/workflows/   Runs them again on GitHub, with secret and security scans
.factory/            Agents' working notes, and shortcuts taken on purpose
benchmarks/          Kit vs. plain agent on 16 tasks with hidden tests
tests/kit/           Tests for the kit itself
```

**Works with:** JavaScript/TypeScript (npm, pnpm, yarn, bun), Python, Go and Rust, including apps in subfolders. Other languages get the safety checks, and the missing tests are reported as a gap. On Windows, use WSL.

**To update:** `git pull` in the kit folder and run `install.sh` on your project again.

**To make GitHub's checks binding:** in Settings → Rules, require a pull request and the `Tests, types, secrets` check for `main`.

## Working on the kit

```bash
./tests/kit/run.sh
```

```bash
./benchmarks/run.sh --dry-run
```

After editing `.claude/agents/`, run `./scripts/sync-codex.sh`.

## Does it help?

Honest answer so far: **it does not make a strong agent write better code.** In two small pilots (5 tasks, one run each) the earlier, heavier version and a plain agent passed all the same hidden checks, and the kit took about 4 times as long. So we removed the parts that slowed it down.

What earned its place was the independent review. In the second pilot it found a real way for a customer to be refunded twice, which the plain agent had not mentioned. We then rebuilt the kit around that review and ran it once on the same app, without hints. In under 4 minutes it proved four ways to lose money or bookings, including that refund, and shipping was refused. It missed a fifth: appointments that overlap but start at different times. The reviewer now has a step for that kind of mistake, but we have not rerun it to see whether it works. This is one app and one run, and the lighter kit has not been benchmarked against a plain agent yet. [How to run the benchmark](benchmarks/README.md).

## Where the engineering skills come from

The kit's engineering skills are adapted from the best public sets, including [pstack](https://github.com/cursor/plugins/tree/main/pstack) by Lauren Tan. [What we read, took and left out](docs/SKILL-RESEARCH.md) explains each choice. The kit keeps the list short on purpose: in [a study of 98 public skills](https://arxiv.org/abs/2603.15401), 92 made no measurable difference. Three of ours made none that we could see, so we deleted them.

## Credits

Ideas from [ponytail](https://github.com/DietrichGebert/ponytail) (lean code), [pstack](https://github.com/cursor/plugins/tree/main/pstack) by Lauren Tan (engineering principles), [Matt Pocock's skills](https://github.com/mattpocock/skills) (bug diagnosis, testing, two-sided review), [superpowers](https://github.com/obra/superpowers) by Jesse Vincent (test-first, systematic debugging), [gstack](https://github.com/garrytan/gstack) by Garry Tan (proven findings only), OpenAI and Thoughtworks writing on harness engineering, and Benovedoz and Milan Jovanović on review and upgrade safety.
