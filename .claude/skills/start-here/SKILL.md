---
name: start-here
description: Turns an idea into a clear product brief and a first working version, or gets to know an existing app. Use for a new product idea, "I want to build…", or when asked to get to know an existing project. Not for a specific change to an existing app.
---

# Start here

Goal: the user sees something real working today, and the project remembers why it exists.

## If an app already exists
1. Read it and run it. Do not change anything yet.
2. Write `PRODUCT.md` from what you find, marking guesses as guesses. Ask the user to correct it.
3. Run `./scripts/verify.sh` and report plainly what is and is not checked. If there are no tests, suggest a first task: tests for the one flow that must never break.
4. Offer the `launch-check` skill if real people already use it.

## If it is a new idea
1. **Understand it.** Ask at most 3 questions, together, with choices and a recommended answer:
   - Who has this problem, and what do they do about it today?
   - What is the one thing a person must be able to do in version 1?
   - Does it need accounts, payments or private data? (This changes cost and risk the most.)
2. **Check it is worth building.** If a spreadsheet, a form or an existing tool would do, say so. That is a good outcome.
3. **Cut it down.** Propose version 1 as 3–5 slices, each something the user can click. Move the rest to "Later". Leave out logins and payments until a slice needs them.
4. **Choose the tools yourself** using `references/stack.md`. Tell the user in one or two sentences what it costs and why. No technology quiz.
5. **Write `PRODUCT.md`** from `references/product-template.md` and get a yes.
6. **Build slice 1** through the normal task flow in `AGENTS.md`: a page that really runs, with one test, and checks passing. Then show it.

Accounts with other services (hosting, database, payments) are created by the user. Give exact clicks, one step at a time, and tell them which `.env` line each key goes on.
