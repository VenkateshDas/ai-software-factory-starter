import test from "node:test";
import assert from "node:assert/strict";
import { createApp } from "../src/server.mjs";

test("homepage renders pricing section", async () => {
  const { server } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const { port } = server.address();
  try {
    const res = await fetch(`http://127.0.0.1:${port}/`);
    assert.equal(res.status, 200);
    const html = await res.text();
    assert.match(html, /Pro Plan/);
  } finally {
    server.close();
  }
});

test("unauthenticated dashboard returns 401", async () => {
  const { server } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const { port } = server.address();
  try {
    const res = await fetch(`http://127.0.0.1:${port}/dashboard`);
    assert.equal(res.status, 401);
  } finally {
    server.close();
  }
});
