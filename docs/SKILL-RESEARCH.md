# Engineering skills: what we read, took and left out

Read on 2026-12-24, at the commits listed in [the notices](../skills/software-factory/assets/project/.claude/skills/THIRD_PARTY_NOTICES.md).

## What the evidence says
- **Most skills do nothing.** [SWE-Skills-Bench](https://arxiv.org/abs/2603.15401) ran 98 public software engineering skills over 3,920 paired tests. 92 had no significant effect, and the average pass rate moved from 76.6% to 76.9%.
- **The few that help add a step the agent would skip.** Gains reached 17.7 points. The harmful ones pushed their own templates over the task, losing up to 17.0 points.
- **Short beats long.** [SkillsBench](https://arxiv.org/abs/2602.12670) found that focused skills with at most three parts beat large bundles.
- **Popular is not proven.** [OpenSkillEval](https://arxiv.org/abs/2605.23657) found that many popular skills do not consistently beat an agent without them.

So a skill belongs here only if it makes the agent do something it would otherwise skip, and a script replaces a paragraph wherever one can.

## About pstack
pstack is Lauren Tan's (poteto) own working method, published under the MIT License in Cursor's official plugin repository. Its README describes daily use at Cursor and experience at Meta and Netflix. Claims about SpaceX's AI teams, and figures such as "11,000 agent PRs a month, 0.5% reverted", come from talk titles and secondary articles. We found no published measurement behind them, so treat them as claims. We used pstack because its procedures are concrete and checkable.

To use the original as well, in Claude Code: `/plugin marketplace add cursor/plugins`, then `/plugin install pstack@cursor-plugins`. It assumes an engineer is steering, and its review panels use several models, so it costs more.

## What we took
| Step an agent tends to skip | From | Where it lives |
| :--- | :--- | :--- |
| Ask "what if it runs twice, at once, or stops halfway?" | pstack | `@reviewer` |
| Have a command that fails before forming a theory | Matt Pocock | `root-cause` |
| After two failed fixes, test what both assumed | pstack | `root-cause` |
| Report a problem only after running something that shows it | pstack, gstack | `@reviewer` |
| Keep a tested map of how to drive this app | pstack | `verify-app` |
| Turn a repeated mistake into something that cannot happen | pstack | `correct-harness` |

**Our addition:** `scripts/prove-tests.mjs`. All of these sets *ask* for tests that would catch a bug. This checks it: it removes the change, then breaks each new rule, and reports what no test notices.

## What we left out
- **Panels of several AI models for design and review.** Costly, and they need more than one provider.
- **Overnight and auto-merge modes.** The person using this kit decides what ships.
- **Long skills** (2,000 words and up in several sets). They fill the agent's memory before it starts.
- **Rules in capital letters and lists of excuses.** The kit blocks the bad outcome with a script instead.
- **pstack's "delete the old way at once".** Right inside your own code, wrong for saved data and live users, so the kit's data rules win.

## What our own test showed
On 2026-12-24 we gave two harder tasks (discount codes in three requests, and a double-booking bug) to a plain agent and to the kit with these skills. Both passed all 22 hidden checks. The kit took 3.6 times as long. The plain agent already did what the skills ask for.

So we deleted `staff-engineer` and `blast-radius`, along with the older `ponytail-lean`, and `root-cause` waits until two fixes have failed. The useful part was the independent reviewer, which proved a double refund the plain agent had not mentioned. The kit now puts its effort there.

This was one run per task with a strong model. A weaker model or a large, messy project may gain more from the skills.

After the rebuild, one run of the new reviewer on the same app, without hints, proved four problems: the double refund, two people paying for one slot, a failed save that blocks every later save, and a payment without a booking. It missed that appointments with different start times can overlap. We added a step that questions whether each rule is itself right, and have not yet tested it.
