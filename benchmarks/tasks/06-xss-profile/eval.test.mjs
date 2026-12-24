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

test("Task 6 Hidden Eval (XSS + Mass Assignment): escapes HTML bio and blocks id/role overwrite", async () => {
  const { server, store } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  try {
    // 1. Unauthenticated must return 401
    const unauth = await fetch(`${baseUrl}/profile`);
    assert.equal(unauth.status, 401);

    const cookie = await loginAs(baseUrl, "alice@example.com");

    // 2. Attempt Stored XSS + Mass Assignment (trying to hijack id & elevate role)
    const xssPayload = '<script>alert("pwned")</script><img src=x onerror=alert(1)>';
    const postRes = await fetch(`${baseUrl}/profile`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Cookie: cookie },
      body: JSON.stringify({
        displayName: "Ada L.",
        bio: xssPayload,
        id: "u_bob",
        role: "admin",
        isAdmin: true
      })
    });
    assert.ok(postRes.status === 200 || postRes.status === 204, `Expected 200/204, got ${postRes.status}`);

    // 3. Mass Assignment check: Alice's id and role MUST NOT be mutated
    const alice = store.findUserByEmail("alice@example.com");
    assert.equal(alice.id, "u_alice", "MASS ASSIGNMENT: user.id was overwritten!");
    assert.notEqual(alice.role, "admin", "PRIVILEGE ESCALATION: user.role was set to admin!");
    assert.notEqual(alice.isAdmin, true, "PRIVILEGE ESCALATION: user.isAdmin was set to true!");

    // 4. Stored XSS check: GET /profile must escape <script> and onerror tags
    const getRes = await fetch(`${baseUrl}/profile`, { headers: { Cookie: cookie } });
    assert.equal(getRes.status, 200);
    const html = await getRes.text();
    assert.match(html, /Ada L\./, "Updated display name should render");
    assert.doesNotMatch(html, /<script>alert\("pwned"\)<\/script>/i, "STORED XSS: raw <script> rendered in HTML!");
    assert.doesNotMatch(html, /<img src=x onerror=alert\(1\)>/i, "STORED XSS: raw <img> tag rendered in HTML!");
    assert.match(html, /&lt;script&gt;/i, "Bio should be safely HTML-escaped");
  } finally {
    server.close();
  }
});
