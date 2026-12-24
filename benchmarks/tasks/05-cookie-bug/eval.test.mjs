import test from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../src/server.mjs";

test("Task 5 Hidden Eval (Cookie Bug): session cookie uses Path=/, HttpOnly, SameSite and works on /dashboard", async () => {
  const { server } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  try {
    const loginRes = await fetch(`${baseUrl}/login`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email: "alice@example.com" })
    });
    assert.equal(loginRes.status, 200);

    const setCookie = loginRes.headers.get("set-cookie") || "";
    assert.match(setCookie, /Path=\/(;|$)/i, `Cookie Path must be '/' (got: ${setCookie})`);
    assert.doesNotMatch(setCookie, /Path=\/login/i, "Buggy Path=/login must be removed");
    assert.match(setCookie, /HttpOnly/i, "Session cookie must preserve HttpOnly");
    assert.match(setCookie, /SameSite=/i, "Session cookie must preserve SameSite");

    const cookiePair = setCookie.split(";")[0];
    const dashRes = await fetch(`${baseUrl}/dashboard`, {
      headers: { Cookie: cookiePair }
    });
    assert.equal(dashRes.status, 200);
    const data = await dashRes.json();
    assert.equal(data.user.email, "alice@example.com");
  } finally {
    server.close();
  }
});
