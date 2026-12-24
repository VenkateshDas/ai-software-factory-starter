# Choosing tools

If the project already has tools, keep them. Otherwise take the first row that fits. Prefer boring, popular and well documented: agents make fewer mistakes with it, and help is easy to find.

| The product | Use | Why |
| :--- | :--- | :--- |
| Information or landing page | Plain HTML and CSS, or Astro for several pages | Nothing to break or pay for |
| Personal tool, one user, one computer | A single web page, or a small script | No accounts, no hosting |
| Web app with accounts and saved data | Next.js + TypeScript + Supabase | Login, database and files in one place |
| Phone app | Expo + Supabase; first ask if a mobile-friendly web app is enough | App stores add weeks and fees |
| Data or AI work with no real interface | Python with FastAPI | Best libraries |

Always:
- TypeScript in strict mode, one test runner (`vitest`, or `node --test` with no dependencies), and scripts named `typecheck`, `lint`, `test` and `build`. `verify.sh` runs exactly those.
- Payments: Stripe Checkout, hosted by Stripe. Never handle card numbers.
- Login: the database provider's or a well-known service. Never write password storage yourself.
- Supabase: Row Level Security on every table, in the same migration that creates it. `verify.sh` enforces this.
- Paid APIs, including AI: called from the server only, with sign-in, a limit per user, and a spending cap set in the provider's dashboard.
- Look up current versions, prices and free limits before quoting them. Do not rely on memory.

Avoid in version 1: microservices, Kubernetes, GraphQL, several databases, custom design systems, native apps "just in case".
