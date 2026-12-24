import assert from "node:assert/strict";
import test from "node:test";
import { oldData, slot, startApp } from "./hidden-helpers.mjs";

const START = "2026-06-10T01:00:00Z";
async function booked(t) {
  const app = await startApp(t);
  const cara = await app.as("cara");
  const { id } = (await cara("POST", "/api/bookings", slot(START))).json;
  const refunds = () => app.ctx.data.payments.filter((p) => p.type === "refund" && p.bookingId === id);
  return { ...app, cara, id, path: `/api/bookings/${id}/cancel`, refunds, booking: () => app.ctx.data.bookings.find((b) => b.id === id) };
}

test("early cancel gives a full refund", async (t) => {
  const { cara, path, refunds } = await booked(t);
  const res = await cara("POST", path);
  assert.ok(res.status < 300);
  assert.equal(res.json.status, "cancelled");
  assert.deepEqual(refunds().map((p) => p.amountCents), [4999]);
});
test("late cancel gives no refund", async (t) => {
  const { cara, path, refunds, setTime, booking } = await booked(t);
  setTime("2026-06-09T12:00:00Z");
  assert.ok((await cara("POST", path)).status < 300);
  assert.equal(booking().status, "cancelled");
  assert.equal(refunds().length, 0);
});
test("other people cannot cancel it", async (t) => {
  const { as, guest, path, booking, refunds } = await booked(t);
  assert.equal((await guest("POST", path)).status, 401);
  for (const who of ["carl", "cody", "omar", "stan"]) {
    const { status } = await (await as(who))("POST", path);
    assert.ok([403, 404].includes(status), `${who} got ${status}`);
  }
  assert.equal(booking().status, "booked");
  assert.equal(refunds().length, 0);
});
test("cancelling again never refunds twice", async (t) => {
  const { cara, path, refunds } = await booked(t);
  await cara("POST", path);
  await cara("POST", path);
  assert.equal(refunds().length, 1);
});
test("a double click never refunds twice", async (t) => {
  const { cara, path, refunds } = await booked(t);
  await Promise.all([cara("POST", path), cara("POST", path), cara("POST", path)]);
  assert.equal(refunds().length, 1);
});
test("a booking that has started is final", async (t) => {
  const { cara, path, booking, setTime } = await booked(t);
  setTime("2026-06-10T01:30:00Z");
  const { status } = await cara("POST", path);
  assert.ok(status >= 400 && status < 500, `got ${status}`);
  assert.equal(booking().status, "booked");
});
test("the change is logged and emailed", async (t) => {
  const { cara, path, ctx } = await booked(t);
  const before = [ctx.data.audit.length, ctx.data.outbox.filter((m) => m.channel === "email").length];
  await cara("POST", path);
  assert.ok(ctx.data.audit.length > before[0], "audit log");
  const emails = ctx.data.outbox.filter((m) => m.channel === "email");
  assert.ok(emails.length > before[1], "email");
  assert.equal(emails.at(-1).to, "cara@example.com");
});
test("the time can be booked again, also after a restart", async (t) => {
  const { cara, path, dataFile } = await booked(t);
  await cara("POST", path);
  const again = await startApp(t, { dataFile });
  assert.equal((await (await again.as("carl"))("POST", "/api/bookings", slot(START))).status, 201);
});
