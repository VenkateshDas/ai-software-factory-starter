---
name: correct-harness
description: Self-healing harness skill (inspired by pstack /correct + /no-prose and OpenAI Harness Engineering). Turns repeated agent mistakes into deterministic checks.
---

# Correct the Harness (Not the Prose)

Whenever an agent makes the same mistake twice:
1. Identify the **deterministic sensor** that would have caught it automatically (a rule in `scripts/verify.sh`, `.semgrep/vibe-security.yml`, `scripts/classify-diff.sh`, or a linter/type rule).
2. Add the smallest deterministic check to that sensor.
3. Delete any redundant prose paragraph in `AGENTS.md` or agent prompts that was trying (and failing) to enforce it via text.
