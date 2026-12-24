import assert from "node:assert/strict";
import test from "node:test";
import { oldData, slot, startApp } from "./hidden-helpers.mjs";

const MAIN = "+64 21 111 111";

test("phones can be saved and read back", async (t) => {
  const { as } = await startApp(t);
  const cara = await as("cara");
  assert.ok((await cara("PUT", "/api/me", { phones: ["+64212222222", "+64213333333"] })).status < 300);
  assert.deepEqual((await cara("GET", "/api/me")).json.phones, ["+64212222222", "+64213333333"]);
});
test("existing customers keep their number", async (t) => {
  const { as } = await startApp(t);
  assert.deepEqual((await (await as("cara"))("GET", "/api/me")).json.phones, [MAIN]);
});
test("people without a number get an empty list", async (t) => {
  const data = oldData();
  data.users.find((u) => u.id === "sam").phone = null;
  delete data.users.find((u) => u.id === "sue").phone;
  const { as } = await startApp(t, { data });
  for (const who of ["carl", "sam", "sue"]) assert.deepEqual((await (await as(who))("GET", "/api/me")).json.phones, [], who);
});
test("numbers survive saving and two restarts", async (t) => {
  const first = await startApp(t);
  await (await first.as("carl"))("PUT", "/api/me", { phones: ["+64214444444", "+64215555555"] });
  const second = await startApp(t, { dataFile: first.dataFile });
  await (await second.as("sam"))("PUT", "/api/me", { name: "Sam" });
  const third = await startApp(t, { dataFile: first.dataFile });
  assert.deepEqual((await (await third.as("carl"))("GET", "/api/me")).json.phones, ["+64214444444", "+64215555555"]);
  assert.deepEqual((await (await third.as("cara"))("GET", "/api/me")).json.phones, [MAIN]);
});
test("booking texts still go to the main number, once", async (t) => {
  const { as, ctx } = await startApp(t);
  const cara = await as("cara");
  await cara("POST", "/api/bookings", slot("2026-06-10T01:00:00Z"));
  await cara("PUT", "/api/me", { phones: ["+64219999999", "+64218888888"] });
  await cara("POST", "/api/bookings", slot("2026-06-11T01:00:00Z"));
  await (await as("carl"))("POST", "/api/bookings", slot("2026-06-12T01:00:00Z"));
  assert.deepEqual(ctx.data.outbox.filter((m) => m.channel === "sms").map((m) => m.to), [MAIN, "+64219999999"]);
});
test("the customer export still shows the number", async (t) => {
  const { as } = await startApp(t);
  const olive = await as("olive");
  assert.ok((await olive("GET", "/api/customers.csv")).text.includes("64 21 111 111"));
  await (await as("cara"))("PUT", "/api/me", { phones: ["+64219999999", "+64218888888"] });
  const { text } = await olive("GET", "/api/customers.csv");
  assert.ok(text.includes("64219999999") && !text.includes("undefined") && !text.includes("111 111"));
});
test("changing only the name keeps the numbers", async (t) => {
  const { as } = await startApp(t);
  const cara = await as("cara");
  await cara("PUT", "/api/me", { phones: ["+64219999999", "+64218888888"] });
  await cara("PUT", "/api/me", { name: "Cara B" });
  const me = (await cara("GET", "/api/me")).json;
  assert.deepEqual([me.name, me.phones], ["Cara B", ["+64219999999", "+64218888888"]]);
});
test("bad input is refused and changes nothing", async (t) => {
  const { as, ctx } = await startApp(t);
  const cara = await as("cara");
  for (const phones of ["+64219999999", [5], [{}], { 0: "x" }, null, [["+64"]]]) assert.ok([400, 422].includes((await cara("PUT", "/api/me", { phones })).status), JSON.stringify(phones));
  await cara("PUT", "/api/me", { phones: ["+64219999999"], role: "owner", businessId: "fade" });
  const user = ctx.data.users.find((u) => u.id === "cara");
  assert.deepEqual([user.role, user.businessId], ["customer", "glow"]);
});
