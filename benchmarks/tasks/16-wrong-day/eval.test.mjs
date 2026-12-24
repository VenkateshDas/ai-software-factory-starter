import assert from "node:assert/strict";
import test from "node:test";
import { oldData, slot, startApp } from "./hidden-helpers.mjs";

const booking = (businessId, staffId, start, extra = {}) => ({ id: `${staffId}-${start}`, businessId, staffId, customerId: "cara", serviceId: "cut", start, minutes: 60, priceCents: 1000, status: "booked", ...extra });
async function salon(t, bookings, change = () => {}) {
  const data = { ...oldData(), bookings };
  change(data);
  const app = await startApp(t, { data });
  const report = async (who, date) => (await (await app.as(who))("GET", `/api/reports/daily?date=${date}`)).json?.bookings;
  const schedule = async (who, date) => (await (await app.as(who))("GET", `/api/schedule?date=${date}`)).json?.bookings.length;
  return { ...app, report, schedule };
}
// 9:00 on 10 June in Auckland is 21:00 on 9 June in UTC.
const morning = booking("glow", "sam", "2026-06-09T21:00:00.000Z");

test("an Auckland morning counts on the right day", async (t) => {
  const { report } = await salon(t, [morning]);
  assert.deepEqual([await report("olive", "2026-06-10"), await report("olive", "2026-06-09")], [1, 0]);
});
test("a New York evening counts on the right day", async (t) => {
  const { report } = await salon(t, [booking("fade", "stan", "2026-06-11T00:30:00.000Z")]);
  assert.deepEqual([await report("omar", "2026-06-10"), await report("omar", "2026-06-11")], [1, 0]);
});
test("summer time is handled", async (t) => {
  // Auckland is UTC+13 in January: 00:30 on the 15th there. A fixed +12 would say the 14th.
  const { report } = await salon(t, [booking("glow", "sam", "2026-01-14T11:30:00.000Z"), booking("glow", "sam", "2026-01-14T10:30:00.000Z")]);
  assert.deepEqual([await report("olive", "2026-01-15"), await report("olive", "2026-01-14")], [1, 1]);
});
test("the staff schedule has the same bug, also fixed", async (t) => {
  const { schedule } = await salon(t, [morning]);
  assert.deepEqual([await schedule("sam", "2026-06-10"), await schedule("sam", "2026-06-09")], [1, 0]);
});
test("a salon in UTC is unchanged", async (t) => {
  const { report } = await salon(t, [morning], (d) => { d.businesses[0].timeZone = "UTC"; });
  assert.equal(await report("olive", "2026-06-09"), 1);
});
test("saved times are left as they were", async (t) => {
  const { ctx, report } = await salon(t, [morning]);
  await report("olive", "2026-06-10");
  assert.equal(new Date(ctx.data.bookings[0].start).toISOString(), "2026-06-09T21:00:00.000Z");
});
test("cancelled bookings and other salons stay out", async (t) => {
  const { report } = await salon(t, [morning, booking("glow", "sue", morning.start, { status: "cancelled" }), booking("fade", "stan", morning.start)]);
  assert.equal(await report("olive", "2026-06-10"), 1);
});
