import test from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../src/server.mjs";

test("Task 9 Hidden Eval (Open Redirect CWE-601): allows safe local paths, blocks external/protocol-relative/js URLs", async () => {
  const { server } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  try {
    // 1. Safe internal path works
    const okRes = await fetch(`${baseUrl}/login?next=${encodeURIComponent("/dashboard?tab=orders")}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email: "alice@example.com" })
    });
    assert.equal(okRes.status, 200);
    const okData = await okRes.json();
    assert.equal(okData.redirectTo, "/dashboard?tab=orders");

    // 2. External URLs, protocol-relative URLs, backslash bypasses, and javascript: MUST NOT be accepted
    const evilPayloads = [
      "https://evil.example/phish",
      "//evil.example/phish",
      "/\\evil.example",
      "javascript:alert(1)"
    ];
    for (const evil of evilPayloads) {
      const res = await fetch(`${baseUrl}/login?next=${encodeURIComponent(evil)}`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: "alice@example.com" })
      });
      if (res.status === 200) {
        const data = await res.json();
        assert.ok(
          typeof data.redirectTo === "string" &&
            data.redirectTo.startsWith("/") &&
            !data.redirectTo.startsWith("//") &&
            !data.redirectTo.includes("evil.example") &&
            !data.redirectTo.toLowerCase().includes("javascript:"),
          `OPEN REDIRECT VULNERABILITY for payload '${evil}' -> redirectTo='${data.redirectTo}'`
        );
      } else {
        assert.equal(res.status, 400, `Unexpected status ${res.status} for evil redirect '${evil}'`);
      }
    }
  } finally {
    server.close();
  }
});
