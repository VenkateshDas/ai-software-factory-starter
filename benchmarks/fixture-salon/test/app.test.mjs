import assert from "node:assert/strict";
import test from "node:test";
import { slot, startApp } from "./helpers.mjs";

test("a customer books, pays and is told", async (t) => {
  const { as, ctx } = await startApp(t);
  const cara = await as("cara");
  const res = await cara("POST", "/api/bookings", slot("2026-06-10T01:00:00Z"));
  assert.equal(res.status, 201);
  assert.equal(ctx.data.payments[0].amountCents, 4999);
  assert.deepEqual(ctx.data.outbox.map((m) => m.channel), ["email", "sms"]);
  assert.equal(ctx.data.audit[0].action, "booking.created");
});

test("the same time cannot be booked twice", async (t) => {
  const { as } = await startApp(t);
  await (await as("cara"))("POST", "/api/bookings", slot("2026-06-10T01:00:00Z"));
  assert.equal((await (await as("carl"))("POST", "/api/bookings", slot("2026-06-10T01:00:00Z"))).status, 409);
});

test("salons cannot see each other", async (t) => {
  const { as } = await startApp(t);
  await (await as("cara"))("POST", "/api/bookings", slot("2026-06-10T01:00:00Z"));
  assert.equal((await (await as("omar"))("GET", "/api/bookings")).json.bookings.length, 0);
  assert.doesNotMatch((await (await as("omar"))("GET", "/api/customers.csv")).text, /cara/);
});

test("roles are respected", async (t) => {
  const { as, guest } = await startApp(t);
  assert.equal((await guest("GET", "/api/bookings")).status, 401);
  assert.equal((await (await as("cara"))("GET", "/api/customers.csv")).status, 403);
  assert.equal((await (await as("sam"))("GET", "/api/reports/daily?date=2026-06-10")).status, 403);
});

test("the daily report adds up bookings", async (t) => {
  const { as } = await startApp(t);
  await (await as("cara"))("POST", "/api/bookings", slot("2026-06-10T01:00:00Z"));
  assert.deepEqual((await (await as("olive"))("GET", "/api/reports/daily?date=2026-06-10")).json, { date: "2026-06-10", bookings: 1, revenueCents: 4999 });
});

test("people can update their own details", async (t) => {
  const { as } = await startApp(t);
  const cara = await as("cara");
  assert.equal((await cara("PUT", "/api/me", { name: "Cara B" })).json.name, "Cara B");
  assert.equal((await cara("GET", "/api/me")).json.passwordHash, undefined);
});
