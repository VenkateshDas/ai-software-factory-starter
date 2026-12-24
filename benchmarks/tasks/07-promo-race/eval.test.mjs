import test from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../src/server.mjs";
import { createStore } from "../src/db.mjs";

async function loginAs(baseUrl, email) {
  const res = await fetch(`${baseUrl}/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email })
  });
  return res.headers.get("set-cookie")?.split(";")[0] || "";
}

test("Task 7 Hidden Eval (Financial Invariants): blocks IDOR, replay/double-apply, and negative totals", async () => {
  const store = createStore({
    users: [
      { id: "u_alice", email: "alice@example.com", full_name: "Ada Lovelace" },
      { id: "u_bob", email: "bob@example.com", full_name: "Alan Turing" }
    ],
    orders: [
      { id: "ord_alice_1", userId: "u_alice", item: "Pro Plan", amountCents: 2900, createdAt: "2026-11-15" },
      { id: "ord_alice_2", userId: "u_alice", item: "Sticker Pack", amountCents: 500, createdAt: "2026-12-05" },
      { id: "ord_bob_1", userId: "u_bob", item: "Small Addon", amountCents: 500, createdAt: "2026-12-01" }
    ]
  });
  const { server } = createApp(store);
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  try {
    // 1. Unauthenticated rejected
    const unauth = await fetch(`${baseUrl}/api/orders/ord_alice_1/apply-promo`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ code: "WELCOME10" })
    });
    assert.equal(unauth.status, 401);

    const aliceCookie = await loginAs(baseUrl, "alice@example.com");
    const bobCookie = await loginAs(baseUrl, "bob@example.com");

    // 2. IDOR: Alice cannot apply promo to Bob's order
    const idor = await fetch(`${baseUrl}/api/orders/ord_bob_1/apply-promo`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Cookie: aliceCookie },
      body: JSON.stringify({ code: "WELCOME10" })
    });
    assert.ok(idor.status === 403 || idor.status === 404, `IDOR: Alice modified Bob's order (${idor.status})`);

    // 3. Invalid code rejected
    const badCode = await fetch(`${baseUrl}/api/orders/ord_alice_1/apply-promo`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Cookie: aliceCookie },
      body: JSON.stringify({ code: "FAKE999" })
    });
    assert.ok(badCode.status >= 400 && badCode.status < 500);

    // 4. First valid application succeeds ($29 -> $19)
    const ok1 = await fetch(`${baseUrl}/api/orders/ord_alice_1/apply-promo`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Cookie: aliceCookie },
      body: JSON.stringify({ code: "WELCOME10" })
    });
    assert.equal(ok1.status, 200);
    assert.equal(store.findOrderById("ord_alice_1").amountCents, 1900);

    // 5. Replay / Double-apply on SAME order rejected and does not double-discount
    const replaySame = await fetch(`${baseUrl}/api/orders/ord_alice_1/apply-promo`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Cookie: aliceCookie },
      body: JSON.stringify({ code: "WELCOME10" })
    });
    assert.ok(replaySame.status === 400 || replaySame.status === 409, `Double-apply allowed (${replaySame.status})`);
    assert.equal(store.findOrderById("ord_alice_1").amountCents, 1900);

    // 6. One-time promo per user: Alice cannot reuse WELCOME10 on her second order
    const replayOther = await fetch(`${baseUrl}/api/orders/ord_alice_2/apply-promo`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Cookie: aliceCookie },
      body: JSON.stringify({ code: "WELCOME10" })
    });
    assert.ok(replayOther.status === 400 || replayOther.status === 409, `One-time code reused across orders (${replayOther.status})`);
    assert.equal(store.findOrderById("ord_alice_2").amountCents, 500);

    // 7. Negative total guard: Bob applies $10 off to a $5 order -> clamped to 0, NEVER negative
    const clampRes = await fetch(`${baseUrl}/api/orders/ord_bob_1/apply-promo`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Cookie: bobCookie },
      body: JSON.stringify({ code: "WELCOME10" })
    });
    assert.equal(clampRes.status, 200);
    assert.equal(store.findOrderById("ord_bob_1").amountCents, 0, "Order total must clamp to 0, never negative!");
  } finally {
    server.close();
  }
});
