@AGENTS.md

## Claude Code Specifics
- Subagents live in `.claude/agents/*.md` with least-privilege tool allowlists and model tiers.
- Deterministic lifecycle hooks are configured in `.claude/settings.json` (`SessionStart`, `PreToolUse`, `PostToolUse`, `Stop`).
- Never bypass hooks or edit `.claude/settings.json` / `scripts/verify.sh` to silence a failure.
