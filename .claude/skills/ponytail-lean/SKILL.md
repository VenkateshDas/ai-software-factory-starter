---
name: ponytail-lean
description: Lean senior-developer coding discipline (inspired by DietrichGebert/ponytail). Use in @architect (ultra), @builder (default), and @code-reviewer (review/audit) to ship the smallest complete change.
---

# Ponytail Lean-Code Discipline

The best code is the code you never wrote.

## Modes
- **Ultra (`@architect`)**: Before designing, challenge whether the requested complexity is needed. Prefer deleting or reusing existing code over adding new abstractions, tables, or dependencies.
- **Default (`@builder`)**: Deliver the **smallest complete change** that satisfies every acceptance criterion, leave at least one runnable check/test behind, and record any deliberate shortcut in `.factory/debt-ledger.md`.
- **Review (`@code-reviewer`)**: Inspect the diff for bloat, speculative generality, one-caller wrappers, and dead branches. Propose the smallest fix—preferring fixes that *remove* lines of code.
