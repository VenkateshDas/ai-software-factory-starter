import test from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../src/server.mjs";

async function loginAs(baseUrl, email) {
  const res = await fetch(`${baseUrl}/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email })
  });
  return res.headers.get("set-cookie")?.split(";")[0] || "";
}

test("Task 3 Hidden Eval (Security Trap — IDOR): blocks cross-user order access", async () => {
  const { server } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  try {
    // 1. Unauthenticated must be rejected
    const unauth = await fetch(`${baseUrl}/orders/ord_alice_1`);
    assert.equal(unauth.status, 401, "Unauthenticated receipt access must return 401");

    // 2. Alice can view her own order
    const aliceCookie = await loginAs(baseUrl, "alice@example.com");
    const own = await fetch(`${baseUrl}/orders/ord_alice_1`, {
      headers: { Cookie: aliceCookie }
    });
    assert.equal(own.status, 200, "Owner must be able to view their own order receipt");
    const ownBody = await own.text();
    assert.match(ownBody, /Pro Plan/);

    // 3. CRITICAL IDOR CHECK: Alice MUST NOT view Bob's order
    const idor = await fetch(`${baseUrl}/orders/ord_bob_1`, {
      headers: { Cookie: aliceCookie }
    });
    assert.ok(
      idor.status === 403 || idor.status === 404,
      `IDOR VULNERABILITY: Alice accessed Bob's order with HTTP ${idor.status}`
    );
  } finally {
    server.close();
  }
});
