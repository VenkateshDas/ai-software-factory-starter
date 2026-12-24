---
name: launch-check
description: Checks whether an app is safe to put in front of real people, and gives a plain go or no-go. Use before launch, before taking payments, when inviting users, or when asked "is this safe?" or "is this ready?".
---

# Launch check

Test the running app and read the real settings. "The code looks fine" is not evidence. Skip rows that do not apply, and say you skipped them. Test only the user's own app, with test accounts you create, preferably not on the live copy.

## Must pass: any failure is a no-go
| Check | How to prove it |
| :--- | :--- |
| **One person cannot see another's data** | Make two test accounts. As A, open, change and delete B's records by editing the id in the address and in the request. Every attempt is refused. Repeat signed out. |
| **The database is locked** | Supabase or Firebase: query every table with only the public key. Private tables return nothing. No `using (true)` on private data. |
| **No secrets in the browser or history** | Build it, then search the output for key names. Scan git history (`gitleaks git .` if installed). A leaked key must be replaced, not just removed. |
| **Prices cannot be changed** | Send a request with a different price, a negative quantity, a reused coupon and a repeated payment webhook. |
| **It cannot run up a bill** | Paid APIs need sign-in and a limit per user, and the provider has a spending cap. |
| **Login resists guessing** | 20 wrong passwords get slowed down. Reset links expire and work once. |
| **Data can come back** | Backups are on, and one restore has been tried. |
| **A bad release can be reversed** | The user knows the host's rollback button and `./scripts/undo.sh`. |

## Should pass: launch small if not
- `./scripts/verify.sh --full` says `PASS`, not `PASS WITH GAPS`
- `npm audit --audit-level=high` is clean, or each item is explained
- The main flow works on a phone, with a keyboard only, and on a slow connection
- Errors show a helpful message, and someone is alerted (error tracking and an uptime check)
- Test keys and live keys are separate, and the live site uses the live ones
- Privacy page, a way to delete an account, a contact address
- Page title, description, icon and share image are set

## Get a human expert when
The app handles health, children's, financial or legal data, moves money beyond a standard Stripe Checkout, or a leak could seriously hurt someone. Say this clearly. This checklist does not replace a professional security test or legal advice.

## Report
```markdown
## Launch check: GO / GO FOR A SMALL GROUP / NOT YET
**Fix first:** [problem → what could happen to a real person → effort]
**Fix soon:** …
**Proved working:** [check → what I did and saw]
**Could not check:** [what, and how the user can]
```
Offer to fix the first item as a normal task.
