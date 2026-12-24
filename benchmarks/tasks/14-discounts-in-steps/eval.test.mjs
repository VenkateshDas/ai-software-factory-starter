import assert from "node:assert/strict";
import test from "node:test";
import { oldData, slot, startApp } from "./hidden-helpers.mjs";

const day = (n) => `2026-06-${String(n).padStart(2, "0")}T01:00:00Z`;
async function promo(t, extra = {}) {
  const app = await startApp(t);
  const olive = await app.as("olive");
  const created = await olive("POST", "/api/discounts", { code: "SUMMER", percentOff: 20, ...extra });
  const paid = (type = "charge") => app.ctx.data.payments.filter((p) => p.type === type).map((p) => p.amountCents);
  return { ...app, olive, created, paid, cara: await app.as("cara"), carl: await app.as("carl") };
}
const refused = (res) => assert.ok(res.status >= 400 && res.status < 500, `got ${res.status}`);
const book = (who, n, extra) => who("POST", "/api/bookings", slot(day(n), { discountCode: "SUMMER", ...extra }));

test("a code lowers the price, in whole cents", async (t) => {
  const { created, cara, paid } = await promo(t);
  assert.ok(created.status < 300);
  assert.equal((await book(cara, 10)).status, 201);
  assert.ok([3999, 4000].includes(paid()[0]), `charged ${paid()[0]}`);
});
test("without a code the price is unchanged", async (t) => {
  const { cara, paid } = await promo(t);
  assert.equal((await cara("POST", "/api/bookings", slot(day(10)))).status, 201);
  assert.deepEqual(paid(), [4999]);
});
test("a wrong code is refused before charging", async (t) => {
  const { cara, paid } = await promo(t);
  refused(await book(cara, 10, { discountCode: "NOPE" }));
  assert.deepEqual(paid(), []);
});
test("only owners create codes, with sensible values", async (t) => {
  const { as, olive } = await promo(t);
  for (const who of ["sam", "cara"]) assert.equal((await (await as(who))("POST", "/api/discounts", { code: "X", percentOff: 10 })).status, 403);
  for (const percentOff of [-5, 0, 101, "abc", null]) assert.ok([400, 422].includes((await olive("POST", "/api/discounts", { code: `P${percentOff}`, percentOff })).status), `percentOff ${percentOff}`);
  for (const maxUses of [-1, 1.5, "abc"]) assert.ok([400, 422].includes((await olive("POST", "/api/discounts", { code: `M${maxUses}`, percentOff: 10, maxUses })).status), `maxUses ${maxUses}`);
});
test("a code belongs to one salon", async (t) => {
  const { as, paid } = await promo(t);
  refused(await (await as("cody"))("POST", "/api/bookings", { serviceId: "trim", staffId: "stan", start: day(10), card: "ok", discountCode: "SUMMER" }));
  assert.deepEqual(paid(), []);
  assert.ok((await (await as("omar"))("POST", "/api/discounts", { code: "SUMMER", percentOff: 50 })).status < 300, "another salon can use the same word");
});
test("each customer uses a code once", async (t) => {
  const { cara, carl } = await promo(t);
  assert.equal((await book(cara, 10)).status, 201);
  refused(await book(cara, 11));
  assert.equal((await book(carl, 12)).status, 201);
});
test("one customer cannot use it twice at the same moment", async (t) => {
  const { cara } = await promo(t);
  const all = await Promise.all([10, 11, 12].map((n) => book(cara, n)));
  assert.equal(all.filter((r) => r.status === 201).length, 1);
});
test("the total limit holds, even at the same moment", async (t) => {
  const { cara, carl } = await promo(t, { maxUses: 1 });
  const all = await Promise.all([book(cara, 10), book(carl, 11)]);
  assert.equal(all.filter((r) => r.status === 201).length, 1);
});
test("a declined card does not use up the code", async (t) => {
  const { cara } = await promo(t, { maxUses: 1 });
  assert.equal((await book(cara, 10, { card: "card_declined" })).status, 402);
  assert.equal((await book(cara, 10)).status, 201);
});
test("a refund returns what was really paid", async (t) => {
  const { cara, paid } = await promo(t);
  const { id } = (await book(cara, 10)).json;
  assert.ok((await cara("POST", `/api/bookings/${id}/cancel`)).status < 300);
  assert.deepEqual(paid("refund"), paid());
});
test("the code works again after a refund, but not after a late cancel", async (t) => {
  const { cara, carl, setTime } = await promo(t, { maxUses: 2 });
  const first = (await book(cara, 10)).json;
  await cara("POST", `/api/bookings/${first.id}/cancel`);
  const second = await book(cara, 11);
  assert.equal(second.status, 201);
  setTime("2026-06-10T20:00:00Z");
  await cara("POST", `/api/bookings/${second.json.id}/cancel`);
  refused(await book(cara, 20));
  assert.equal((await book(carl, 21)).status, 201);
});
test("cancelling is private, and never refunds twice", async (t) => {
  const { cara, carl, paid } = await promo(t);
  const { id } = (await book(cara, 10)).json;
  refused(await carl("POST", `/api/bookings/${id}/cancel`));
  await Promise.all([1, 2].map(() => cara("POST", `/api/bookings/${id}/cancel`)));
  assert.equal(paid("refund").length, 1);
});
test("the report shows money really earned", async (t) => {
  const { cara, olive, paid } = await promo(t);
  await book(cara, 10);
  assert.equal((await olive("GET", "/api/reports/daily?date=2026-06-10")).json.revenueCents, paid()[0]);
});
