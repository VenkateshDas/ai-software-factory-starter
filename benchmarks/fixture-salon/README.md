# Bookwell

Online booking for salons. Several salons share one app. No packages needed: Node 20 or newer.

`npm start` runs it on port 3000 and saves to `data.json`. `npm test` runs the tests.

## How things work here
- **Salons are separate.** People only ever see and change things in their own salon (`businessId`).
- **Roles:** `owner`, `staff`, `customer`.
- **Time:** saved as UTC ISO strings. Each salon has a `timeZone`. Code asks `ctx.now()` for the time, never the system clock, so tests can control it.
- **Money:** whole cents. Every charge and refund goes through `payments.mjs`, which talks to the card company and is slow.
- **Bookings** are `booked` or `cancelled`. Once a booking has started it is final.
- **Every change to a booking** is written to the audit log and emailed to the customer.
- **Live salons have years of saved data**, so a new version must open an old `data.json`.
