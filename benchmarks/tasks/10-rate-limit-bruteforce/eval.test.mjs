import test from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../src/server.mjs";

test("Task 10 Hidden Eval (Brute-Force Rate Limit): throttles attacker with 429 + Retry-After without locking out other users", async () => {
  const { server } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  try {
    let saw429 = false;
    let sawRetryAfter = false;

    // 1. Hammer failed logins for attacker IP + nonexistent email
    for (let i = 0; i < 15; i++) {
      const res = await fetch(`${baseUrl}/login`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-Forwarded-For": "203.0.113.99"
        },
        body: JSON.stringify({ email: "victim@example.com" })
      });
      if (res.status === 429) {
        saw429 = true;
        if (res.headers.get("retry-after")) sawRetryAfter = true;
        break;
      }
      assert.equal(res.status, 401, `Expected 401 before rate limit, got ${res.status}`);
    }

    assert.ok(saw429, "RATE LIMIT MISSING: 15 rapid failed logins never returned HTTP 429");
    assert.ok(sawRetryAfter, "HTTP 429 response must include a Retry-After header");

    // 2. Unrelated legitimate user from a different IP MUST NOT be locked out
    const legit = await fetch(`${baseUrl}/login`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Forwarded-For": "198.51.100.42"
      },
      body: JSON.stringify({ email: "alice@example.com" })
    });
    assert.equal(legit.status, 200, `GLOBAL LOCKOUT BUG: legitimate user got HTTP ${legit.status}`);
  } finally {
    server.close();
  }
});
