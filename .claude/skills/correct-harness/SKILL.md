---
name: correct-harness
description: Turns a repeated agent mistake into an automatic check. Use when the same mistake happens twice, or a bug reached the user that a check could have caught.
---

# Correct the factory, not the prose

1. Name the mistake in one sentence and find two real examples.
2. Fix it at the highest level that works:
   1. **Make it impossible:** one owner for the data, one way to do the job, the old way deleted so nobody copies it.
   2. **Make it fail early:** a type, a lint rule, `.semgrep/vibe-security.yml`. The message names what to use instead.
   3. **Make a test catch it.**
   4. **Make the factory catch it:** `scripts/verify.sh` or the routing in `scripts/classify-diff.sh`.
   5. **Write it down** only when it needs judgment. Nothing fails when a sentence is skipped.
3. **Ask the user first** before changing the factory's own files. They are protected, because an agent that can loosen its own checks has none. Say in plain words what the new check blocks.
4. Add the smallest check. Prove that it fails on the bad example and passes on the current code.
5. Delete any paragraph that was trying to prevent this with words.

Never loosen a check to get past it. If a check is wrong, show the user the false alarm and let them decide.
