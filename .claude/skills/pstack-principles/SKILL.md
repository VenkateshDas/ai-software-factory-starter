---
name: pstack-principles
description: Core engineering principles from Lauren Tan's pstack (cursor/plugins/pstack). Applied selectively by specialists and cited with the exact decision they changed.
---

# pstack Engineering Foundations

Cite a principle ONLY when it actually changes a concrete decision:

1. **Foundational Thinking (`@architect`)**: Choose the right data structures and state boundaries first; business logic becomes simple afterward.
2. **Subtract Before You Add (`@architect`, `@code-reviewer`)**: Delete obsolete paths and dead weight before layering new code.
3. **Redesign from First Principles (`@architect`)**: Integrate a new requirement as if it had been designed in from day one—avoid bolting adapters onto adapters.
4. **Laziness Protocol (`@builder`)**: Prefer deletion and the smallest complete change over clever abstractions.
5. **Minimize Reader Load (`@builder`, `@code-reviewer`)**: Collapse one-caller wrappers, keep control flow flat, and strip comments that merely restate the code (`/unslop`).
6. **Attack the Premise (`@debugger`)**: After 2 failed fixes, write down the shared assumption both attempts relied on and test it directly before writing another line of code.
7. **Prove It Works (`@verifier`)**: A green build is not proof. Run the real app/endpoint, inspect real responses/DOM/console, and capture evidence.
8. **Correct & No-Prose (`Leader`)**: When the agent repeats a mistake twice, encode the check in `scripts/verify.sh`, ESLint, or `.semgrep/vibe-security.yml` and delete prose rules.
