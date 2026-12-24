---
name: verify-app
description: Proves an app works by using it like a real person in a browser and saving screenshots. Use after any visible change, or when asked whether something really works.
---

# Verify the app

1. **Start it.** Use the project's own dev command on a free port. Remember the process you started and stop only that one at the end.
2. **Use it.** Do every "Done when" item from the spec in the browser (Chrome DevTools tools). For each, note what you did and what you saw.
3. **Try to break it.** Empty form, wrong input, double click, refresh halfway, back button, signed out, and a second user opening the first user's page.
4. **Look at it.** Take screenshots at 1280px and 375px wide into `<run_dir>/proof/`, then open them and look. Check overlap, cut-off text, unreadable contrast, and missing empty, loading or error states.
5. **Listen to it.** No console errors, no failed requests (4xx or 5xx) you did not cause on purpose.
6. **Keyboard only.** Tab through the main flow. Focus is visible, and every control has a name.

No browser available? Send real requests with `curl`, and state that nobody has looked at the screen. For an API-only change, requests are enough: success, not signed in, wrong user, bad input.

Do not judge speed on a dev server. Use a production build for that.
