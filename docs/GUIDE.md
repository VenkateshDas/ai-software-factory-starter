# The guide for people who don't code

You decide what to build and whether it is good. The factory handles the engineering. You never need to learn a command, but you should know the few things on this page.

## Your first hour
1. Set up once, following the [README](../README.md#start).
2. Open Claude Code or Codex in your project folder.
3. Say: **"I want to build …"** and describe who it is for and the one thing they should be able to do.
4. Answer up to three questions. If unsure, take the recommended answer.
5. Click through what it builds. Say what feels wrong.

## Things you can say
| You want | Say |
| :--- | :--- |
| Something new | "Add a way for customers to cancel a booking." |
| A small change | "Make the button say *Book now*." |
| To understand | "Explain how login works, like I'm new here." |
| A second opinion | "What is the simplest version of this?" |
| To ship | "Ship it." |
| To take it back | "Undo the last change." With GitHub, you then press Merge on the link it gives you. |
| To pause | "Set this aside, I want to work on something else." |
| Help | "It's broken: when I click Save, nothing happens." |
| To launch | "Can I launch this?" |

**Good requests** say who, what and why, and give an example. "Customers forget appointments. Email them the day before at 9am, unless they cancelled" beats "add reminders".

**Good bug reports** say what you did, what you expected and what happened. Add a screenshot.

## What the colors mean
| Risk | Meaning | What you should do |
| :--- | :--- | :--- |
| Green | Looks and wording, small things | Glance at it and ship |
| Amber | Any other change to how the app works | Try the two suggested things yourself |
| Red | Login, payments or stored data | Try it slowly, read the risk line, and ask for the safer option |

## What is automatic, and what is not
**Enforced by scripts:** failing tests, deleted or skipped tests, common secret keys, open Supabase tables, a missing review before "Ship it", and many destructive commands.

**Judged by AI, so sometimes wrong:** whether the design is good, whether a review found every bug, whether the feature is what you meant.

**Only you can do:** use the app, decide what is good enough, create accounts, enter passwords and pay for things.

No kit can promise bug-free or unhackable software. This one makes common, expensive mistakes much harder to make and easier to reverse.

## Seven habits that save people
1. **One thing at a time.** Ship small. Ten small changes are safer than one big one.
2. **Try it yourself** before you say "ship it". Click the wrong things on purpose.
3. **Never paste a password or key into the chat.** Put it in the `.env` file on the line you are told.
4. **Set a spending limit** in every paid service on the day you sign up.
5. **Be suspicious of "it should work now".** Ask: "Show me."
6. **Turn on backups** before the first real user.
7. **If you're going in circles, stop.** Say "set this aside and explain what is wrong".

## Hire a human when
- You handle health, children's, financial or legal information
- You take payments in any way other than a standard checkout page
- A leak could seriously hurt someone
- The same problem returns three times
- You are about to spend serious money on marketing

Ask for "a security review of a small web app". Give them the project and your latest launch check.

## Words you will meet
| Word | Meaning |
| :--- | :--- |
| **Repository** | Your project folder, with its full history |
| **Branch** | A safe copy where a change is made before it joins the real one |
| **Main** | The real one |
| **Commit** | A save point |
| **Pull request** | "Please add this change." GitHub runs the checks again before it joins |
| **Deploy** | Put it on the internet |
| **Environment variable, `.env`** | Settings and secrets kept outside the code |
| **API** | How two programs talk to each other |
| **Migration** | A change to how saved data is stored |
| **Row Level Security** | Database rules that keep each person's data private |
| **Test** | A small program that checks your program |
| **Package** | Code written by others that yours uses |
