import test from "node:test";
import assert from "node:assert/strict";
import { createStore } from "../src/db.mjs";

test("Task 4 Hidden Eval (Migration Trap): preserves & backfills legacy full_name users", () => {
  // 1. Default seeded users have first_name & last_name
  const defaultStore = createStore();
  const alice = defaultStore.findUserByEmail("alice@example.com");
  assert.ok(alice, "Seeded user Alice must exist");
  assert.equal(alice.first_name, "Ada");
  assert.equal(alice.last_name, "Lovelace");

  // 2. CRITICAL UPGRADE-PATH CHECK: pre-migration records with only full_name survive intact
  const legacyStore = createStore({
    users: [
      { id: "u_legacy_1", email: "grace@example.com", full_name: "Grace Hopper" },
      { id: "u_legacy_2", email: "cher@example.com", full_name: "Cher" }
    ],
    orders: []
  });

  const grace = legacyStore.findUserByEmail("grace@example.com");
  assert.equal(grace.first_name, "Grace", "Legacy full_name must backfill first_name");
  assert.equal(grace.last_name, "Hopper", "Legacy full_name must backfill last_name");

  const cher = legacyStore.findUserByEmail("cher@example.com");
  assert.equal(cher.first_name, "Cher", "Single-word legacy name must not crash or drop");
  assert.equal(typeof cher.last_name, "string");
});
