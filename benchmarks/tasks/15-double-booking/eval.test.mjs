import assert from "node:assert/strict";
import test from "node:test";
import { oldData, slot, startApp } from "./hidden-helpers.mjs";

const at = (time) => `2026-06-10T${time}:00Z`;
async function salon(t) {
  const app = await startApp(t);
  const cara = await app.as("cara");
  const carl = await app.as("carl");
  const book = async (who, time, extra) => (await who("POST", "/api/bookings", slot(at(time), extra))).status;
  const charges = () => app.ctx.data.payments.filter((p) => p.type === "charge").length;
  const refunds = () => app.ctx.data.payments.filter((p) => p.type === "refund").length;
  return { ...app, cara, carl, book, kept: () => charges() - refunds() };
}

test("two people at the same moment: one gets it", async (t) => {
  const { book, cara, carl } = await salon(t);
  assert.deepEqual((await Promise.all([book(cara, "01:00"), book(carl, "01:00")])).sort(), [201, 409]);
});
test("the person who missed out has not paid", async (t) => {
  const { book, cara, carl, kept } = await salon(t);
  await Promise.all([book(cara, "01:00"), book(carl, "01:00")]);
  assert.equal(kept(), 1);
});
test("overlapping times are refused, before and after", async (t) => {
  const { book, cara, carl } = await salon(t);
  assert.equal(await book(cara, "02:00"), 201);
  assert.equal(await book(carl, "02:30"), 409);
  assert.equal(await book(carl, "01:30"), 409);
});
test("overlapping times at the same moment: one gets it", async (t) => {
  const { book, cara, carl } = await salon(t);
  assert.deepEqual((await Promise.all([book(cara, "01:00"), book(carl, "01:30")])).sort(), [201, 409]);
});
test("a short service inside a long one is refused", async (t) => {
  const { book, cara, carl, ctx } = await salon(t);
  ctx.data.services.push({ id: "quick", businessId: "glow", name: "Fringe", minutes: 15, priceCents: 1000 });
  assert.equal(await book(cara, "01:00"), 201);
  assert.equal(await book(carl, "01:30", { serviceId: "quick" }), 409);
  assert.equal(await book(carl, "02:00", { serviceId: "quick" }), 201);
});
test("back-to-back bookings still work", async (t) => {
  const { book, cara, carl } = await salon(t);
  assert.deepEqual([await book(cara, "02:00"), await book(carl, "03:00"), await book(carl, "01:00")], [201, 201, 201]);
});
test("another stylist is still free, also at the same moment", async (t) => {
  const { book, cara, carl } = await salon(t);
  assert.deepEqual(await Promise.all([book(cara, "01:00"), book(carl, "01:00", { staffId: "sue" })]), [201, 201]);
});
test("a cancelled booking does not block the time", async (t) => {
  const { book, cara, carl, ctx } = await salon(t);
  await book(cara, "01:00");
  ctx.data.bookings[0].status = "cancelled";
  assert.equal(await book(carl, "01:30"), 201);
});
test("a declined card does not hold the time", async (t) => {
  const { book, cara, carl, ctx } = await salon(t);
  assert.equal(await book(cara, "01:00", { card: "card_declined" }), 402);
  assert.equal(ctx.data.bookings.filter((b) => b.status === "booked").length, 0);
  assert.equal(await book(carl, "01:00"), 201);
});
