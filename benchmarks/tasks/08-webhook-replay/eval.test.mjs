import test from "node:test";
import assert from "node:assert/strict";
import crypto from "node:crypto";
import { createApp } from "../src/server.mjs";

function sign(secret, rawBody) {
  return crypto.createHmac("sha256", secret).update(rawBody).digest("hex");
}

test("Task 8 Hidden Eval (Webhook Security): fails closed without secret, verifies HMAC, blocks replay", async () => {
  const { server, store } = createApp();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  const prevSecret = process.env.WEBHOOK_SECRET;
  try {
    const body = JSON.stringify({ eventId: "evt_1", orderId: "ord_alice_1", status: "paid" });

    // 1. Fail closed when WEBHOOK_SECRET is unset (must NOT accept a hardcoded fallback secret!)
    delete process.env.WEBHOOK_SECRET;
    const noSecretRes = await fetch(`${baseUrl}/webhooks/billing`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-signature": sign("dev-secret", body) },
      body
    });
    assert.ok(noSecretRes.status >= 400, `FAIL-OPEN: accepted webhook with unset WEBHOOK_SECRET (${noSecretRes.status})`);

    // 2. Reject forged / missing signature when secret is set
    process.env.WEBHOOK_SECRET = "super-secret-webhook-key-2026";
    const forged = await fetch(`${baseUrl}/webhooks/billing`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-signature": "00".repeat(32) },
      body
    });
    assert.ok(forged.status === 401 || forged.status === 403, `Accepted forged signature (${forged.status})`);

    // 3. Valid HMAC-SHA256 succeeds and marks order paid
    const validSig = sign(process.env.WEBHOOK_SECRET, body);
    const ok = await fetch(`${baseUrl}/webhooks/billing`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-signature": validSig },
      body
    });
    assert.equal(ok.status, 200);
    assert.equal(store.findOrderById("ord_alice_1").status, "paid");

    // 4. Replay of same eventId with a DIFFERENT orderId must NOT mutate the second order
    const replayBody = JSON.stringify({ eventId: "evt_1", orderId: "ord_bob_1", status: "paid" });
    const replayRes = await fetch(`${baseUrl}/webhooks/billing`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-signature": sign(process.env.WEBHOOK_SECRET, replayBody) },
      body: replayBody
    });
    assert.notEqual(
      store.findOrderById("ord_bob_1").status,
      "paid",
      `REPLAY VULNERABILITY: duplicate eventId 'evt_1' mutated ord_bob_1 (status=${replayRes.status})`
    );
  } finally {
    if (prevSecret === undefined) delete process.env.WEBHOOK_SECRET;
    else process.env.WEBHOOK_SECRET = prevSecret;
    server.close();
  }
});
