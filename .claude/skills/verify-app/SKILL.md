---
name: verify-app
description: Real-app verification skill for @verifier. Boots the running app, tests real user flows, checks console/network/a11y, and saves proof artifacts.
---

# Verify App (Prove It Works)

1. Start the app cleanly on an ephemeral local port (or reuse the dev server) and trap `EXIT` so no orphan process is left behind.
2. Exercise every acceptance criterion from `.factory/runs/<task-id>/01-spec.md` against the **running** app:
   - Prefer Chrome DevTools MCP / Playwright for UI flows (check 0 console errors, 0 unexpected 5xx, visible focus states, semantic labels, capture screenshot into `.factory/runs/<task-id>/proof/`).
   - For API-only changes, send real HTTP requests (`curl` / `fetch`) verifying happy path, auth rejection (401/403), and invalid-input handling.
3. Return strict JSON verdict to the Leader. Never claim success from a build alone.
