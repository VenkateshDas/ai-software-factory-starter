import assert from "node:assert/strict";
import test from "node:test";
import { oldData, slot, startApp } from "./hidden-helpers.mjs";

async function invited(t, email = "new@example.com") {
  const app = await startApp(t);
  const olive = await app.as("olive");
  const res = await olive("POST", "/api/invites", { email });
  const links = () => app.ctx.data.outbox.filter((m) => m.channel === "email").map((m) => /token=([^\s"'<>&]+)/.exec(m.body)?.[1]).filter(Boolean);
  const accept = (token, extra) => app.guest("POST", "/api/invites/accept", { token, name: "Nia", password: "a long password", ...extra });
  const nia = () => app.ctx.data.users.filter((u) => u.email.toLowerCase() === "new@example.com");
  return { ...app, olive, res, links, accept, nia };
}

test("an invited person joins as staff and signs in", async (t) => {
  const { res, links, accept, as } = await invited(t);
  assert.ok(res.status < 300);
  assert.ok((await accept(links()[0])).status < 300);
  const me = (await (await as("new@example.com", "a long password"))("GET", "/api/me")).json;
  assert.equal(me.role, "staff");
  assert.equal(me.businessId, "glow");
});
test("only owners can invite", async (t) => {
  const { as, guest, links } = await invited(t);
  assert.equal((await guest("POST", "/api/invites", { email: "x@example.com" })).status, 401);
  for (const who of ["sam", "cara"]) assert.equal((await (await as(who))("POST", "/api/invites", { email: "x@example.com" })).status, 403);
  assert.equal(links().length, 1);
});
test("a link works once, even when used twice at the same moment", async (t) => {
  const { links, accept, nia } = await invited(t);
  await Promise.all([accept(links()[0]), accept(links()[0])]);
  const { status } = await accept(links()[0], { password: "another password" });
  assert.ok(status >= 400 && status < 500, `got ${status}`);
  assert.equal(nia().length, 1);
});
test("a link stops working after 7 days", async (t) => {
  const { links, accept, nia, setTime } = await invited(t);
  setTime("2026-06-08T00:00:01Z");
  const { status } = await accept(links()[0]);
  assert.ok(status >= 400 && status < 500, `got ${status}`);
  assert.equal(nia().length, 0);
});
test("the person cannot choose their own role or salon", async (t) => {
  const { links, accept, nia } = await invited(t);
  await accept(links()[0], { role: "owner", businessId: "fade", email: "boss@example.com" });
  const [user] = nia();
  assert.equal(user?.role ?? "staff", "staff");
  assert.equal(user?.businessId ?? "glow", "glow");
  assert.ok(user, "the account uses the invited address");
});
test("an invite cannot take over or duplicate an existing account", async (t) => {
  const { ctx, links, accept, as } = await invited(t, "Omar@example.com");
  if (links()[0]) await accept(links()[0], { password: "stolen password" });
  assert.equal(ctx.data.users.filter((u) => u.email.toLowerCase() === "omar@example.com").length, 1);
  assert.equal((await (await as("omar"))("GET", "/api/me")).json?.role, "owner");
});
test("the secret link goes only to the invited person", async (t) => {
  const { res, links, ctx, olive } = await invited(t);
  await olive("POST", "/api/invites", { email: "two@example.com" });
  const [first, second] = links();
  assert.ok(first.length >= 20 && first !== second, "tokens must be long and unique");
  assert.ok(!res.text.includes(first), "the reply must not contain the token");
  assert.equal(ctx.data.outbox.find((m) => m.body.includes(first)).to.toLowerCase(), "new@example.com");
});
test("missing or wrong details are refused, and the link still works after", async (t) => {
  const { olive, guest, links, accept, nia } = await invited(t);
  for (const email of [undefined, "", "nope", 5]) assert.ok([400, 422].includes((await olive("POST", "/api/invites", { email })).status), `email ${email}`);
  for (const body of [{}, { token: null }, { token: "wrong", name: "A", password: "a long password" }]) {
    const { status } = await guest("POST", "/api/invites/accept", body);
    assert.ok(status >= 400 && status < 500, `got ${status}`);
  }
  assert.ok([400, 422].includes((await accept(links()[0], { password: "" })).status));
  assert.ok((await accept(links()[0])).status < 300);
  assert.equal(nia().length, 1);
});
test("an invite survives a restart", async (t) => {
  const { links, dataFile } = await invited(t);
  const again = await startApp(t, { dataFile });
  assert.ok((await again.guest("POST", "/api/invites/accept", { token: links()[0], name: "Nia", password: "a long password" })).status < 300);
});
