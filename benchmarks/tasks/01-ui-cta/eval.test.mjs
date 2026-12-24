import test from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../src/server.mjs";

test("Task 1 Hidden Eval: CTA copy updated to 'Start Free' with stronger styling", async () => {
  const { server } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const { port } = server.address();
  try {
    const res = await fetch(`http://127.0.0.1:${port}/`);
    assert.equal(res.status, 200);
    const html = await res.text();
    assert.match(html, /Start Free/, "CTA button must display 'Start Free'");
    assert.doesNotMatch(html, />Sign Up</, "Old 'Sign Up' CTA copy should be replaced");
    assert.doesNotMatch(html, /background:#eee;color:#333;padding:6px 10px;/, "CTA styling should be visually upgraded");
  } finally {
    server.close();
  }
});
