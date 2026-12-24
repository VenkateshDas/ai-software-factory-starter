---
name: root-cause
description: Finds and fixes the real cause of a bug instead of its symptom. Use after two failed fixes, or when a problem happens only sometimes.
---

# Root cause

## 1. Get one command that fails
Before any theory, have a command you have **already run** that shows the user's exact symptom, in seconds. A test, a request, a script. If you are reading code to form a theory and have no such command, stop and build it.
- **Only sometimes?** Raise the rate: run it 100 times, run copies at once, add a delay where two things could cross.
- **Cannot reproduce it?** Say so, list what you tried, and ask for the one thing that would help. Do not guess.

Then cut it down until everything left is needed for the failure.

## 2. Rule causes out
List 3 to 5 possible causes. Each must predict something: "if it is X, changing Y makes it stop". Test the one that rules out the most, one change at a time. Look at real values, not at what the code should do. Tag temporary logs (`DEBUG-x1`) so one search removes them.

**There may be more than one cause.** After you find one, ask whether it explains every report. If not, keep going.

## 3. Fix the first wrong decision
- Go back from the symptom to the first place the system did something it should not have.
- Could that state happen legitimately? Handle it there. Should it never exist? Fix what created it. A guard, retry or swallowed error further down hides the bug.
- Search for the same mistake elsewhere and fix every copy.
- Ask who was already affected: wrong charges, bad saved records. Tell the user.

Two fixes failed? Write down what both assumed, and test that before a third.

## 4. Prove it
The failing command becomes a test. Watch it fail without the fix and pass with it: `node scripts/prove-tests.mjs`. Run the original steps again, remove the temporary logs, and put the cause in the commit message.
