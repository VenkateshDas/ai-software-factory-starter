---
name: verify-app
description: Proves an app works by using it like a real person in a browser and saving screenshots. Use after any visible change, or when asked whether something really works.
---

# Verify the app

**Read `.factory/app-map.md` first.** It says how to start this app, sign in, and reach each feature. If it is missing, write it as you go, under 60 lines, from commands you ran and saw work: start and "ready" signal, test accounts and data, one line per main feature (how to reach it, what proves it works), gotchas. If it is wrong, correct it. Never write a password or key in it: say where to find them.

1. **Start it.** Use the project's own dev command on a free port. Remember the process you started and stop only that one at the end.
2. **Use it.** Do everything the user asked for (`01-goal.md`) in the browser (Chrome DevTools tools). For each, note what you did and what you saw, and check what happened behind the screen too: the saved record, the message sent, the charge made.
3. **Try to break it.** Empty form, wrong input, double click, refresh halfway, back button, signed out, and a second user opening the first user's page.
4. **Look at it.** Take screenshots at 1280px and 375px wide into `<run_dir>/proof/`, then open them and look. Check overlap, cut-off text, unreadable contrast, and missing empty, loading or error states.
5. **Listen to it.** No console errors, no failed requests (4xx or 5xx) you did not cause on purpose.
6. **Keyboard only.** Tab through the main flow. Focus is visible, and every control has a name.

No browser available? Send real requests with `curl`, and state that nobody has looked at the screen. For an API-only change, requests are enough: success, not signed in, wrong user, bad input.

Do not judge speed on a dev server. Use a production build for that.
