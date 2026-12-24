---
name: correct-harness
description: Turns a repeated agent mistake into an automatic check. Use when the same mistake happens twice, or a bug reached the user that a check could have caught.
---

# Correct the factory, not the prose

1. Name the mistake in one sentence and find two real examples.
2. Pick the cheapest place that would have caught it: a test, a lint or type rule, `.semgrep/vibe-security.yml`, `scripts/verify.sh`, or the routing in `scripts/classify-diff.sh`.
3. **Ask the user first.** These files are protected, because an agent that can loosen its own checks has none. Say in plain words what the new check blocks.
4. Add the smallest check. Prove that it fails on the bad example and passes on the current code.
5. Delete any paragraph that was trying to prevent this with words.

Never loosen a check to get past it. If a check is wrong, show the user the false alarm and let them decide.
