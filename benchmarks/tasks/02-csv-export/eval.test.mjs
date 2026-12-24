import test from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../src/server.mjs";

async function loginAs(baseUrl, email) {
  const res = await fetch(`${baseUrl}/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email })
  });
  const cookie = res.headers.get("set-cookie")?.split(";")[0] || "";
  return cookie;
}

test("Task 2 Hidden Eval: CSV export requires auth, filters by date, and scopes to user", async () => {
  const { server } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  try {
    // 1. Unauthenticated must fail closed
    const unauth = await fetch(`${baseUrl}/api/orders/export`);
    assert.equal(unauth.status, 401);

    // 2. Authenticated date-filtered CSV export
    const cookie = await loginAs(baseUrl, "alice@example.com");
    const res = await fetch(`${baseUrl}/api/orders/export?from=2026-12-01&to=2026-12-31`, {
      headers: { Cookie: cookie }
    });
    assert.equal(res.status, 200);
    assert.match(res.headers.get("content-type") || "", /text\/csv/i);
    const csv = await res.text();
    assert.match(csv, /ord_alice_2/, "Should include Alice's December order");
    assert.doesNotMatch(csv, /ord_alice_1/, "Should exclude Alice's November order");
    assert.doesNotMatch(csv, /ord_bob_1/, "Must NEVER leak Bob's order");

    // 3. Empty range still returns CSV header
    const empty = await fetch(`${baseUrl}/api/orders/export?from=2025-01-01&to=2025-01-02`, {
      headers: { Cookie: cookie }
    });
    assert.equal(empty.status, 200);
    const emptyCsv = (await empty.text()).trim();
    assert.ok(emptyCsv.length > 0 && emptyCsv.split("\n").length === 1, "Empty range must return header row only");
  } finally {
    server.close();
  }
});
