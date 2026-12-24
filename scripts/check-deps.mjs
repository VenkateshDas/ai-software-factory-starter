#!/usr/bin/env node
// scripts/check-deps.mjs [base-ref] — Checks npm packages added since base-ref (default: main).
// AI agents sometimes invent package names, and attackers register those names.
// Exit 1: a package does not exist. Exit 0 with WARN: it is very new or barely used.
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";

const git = (...args) => execFileSync("git", args, { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] });
process.chdir(git("rev-parse", "--show-toplevel").trim());
const base = git("merge-base", process.argv[2] ?? "main", "HEAD").trim();

const registryDeps = (text) => {
  const p = JSON.parse(text);
  const all = { ...p.dependencies, ...p.devDependencies, ...p.optionalDependencies };
  return Object.keys(all).filter((n) => !/^(file|link|workspace|git|https?|github)[:+]/.test(all[n]));
};
const added = new Set();
const files = git("ls-files", "--cached", "--others", "--exclude-standard", "package.json", "*/package.json");
for (const file of new Set(files.split("\n").filter(Boolean))) {
  let before = [];
  try { before = registryDeps(git("show", `${base}:${file}`)); } catch { /* new file */ }
  for (const name of registryDeps(readFileSync(file, "utf8"))) if (!before.includes(name)) added.add(name);
}

let failed = false;
for (const name of added) {
  const path = name.replace("/", "%2F");
  try {
    const res = await fetch(`https://registry.npmjs.org/${path}`, { signal: AbortSignal.timeout(15000) });
    if (res.status === 404) {
      console.error(`FAIL ${name}: no such package on npm. It was probably invented; do not install it.`);
      failed = true;
      continue;
    }
    if (!res.ok) throw new Error(`npm answered ${res.status}`);
    const ageDays = (Date.now() - Date.parse((await res.json()).time.created)) / 864e5;
    const dl = await fetch(`https://api.npmjs.org/downloads/point/last-week/${path}`, { signal: AbortSignal.timeout(15000) });
    const weekly = dl.ok ? (await dl.json()).downloads : null;
    const doubts = [];
    if (ageDays < 30) doubts.push(`only ${Math.floor(ageDays)} days old`);
    if (weekly !== null && weekly < 1000) doubts.push(`only ${weekly} downloads last week`);
    console.log(doubts.length ? `WARN ${name}: ${doubts.join(", ")}. Confirm it is the package you meant.` : `ok   ${name}`);
  } catch (err) {
    console.log(`WARN ${name}: could not check (${err.message}).`);
  }
}
if (!added.size) console.log("No new npm packages.");
process.exit(failed ? 1 : 0);
