#!/usr/bin/env node
// scripts/check-deps.mjs — Do these npm packages exist, and does anyone use them?
//   check-deps.mjs --names a b   check packages by name, before installing them (the command guard does this)
//   check-deps.mjs [base-ref]    check packages added to package.json since base-ref (default: the main branch)
// AI agents sometimes invent package names, and attackers register those names.
// Exit 1: a package does not exist. Exit 0 with WARN: very new, barely used, or could not be checked.
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";

const git = (...args) => execFileSync("git", args, { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] });
const registry = (process.env.FACTORY_REGISTRY ?? "https://registry.npmjs.org").replace(/\/$/, "");
const downloads = process.env.FACTORY_REGISTRY ? `${registry}/downloads` : "https://api.npmjs.org/downloads/point/last-week";

const registryDeps = (text) => {
  const p = JSON.parse(text);
  const all = { ...p.dependencies, ...p.devDependencies, ...p.optionalDependencies };
  return Object.keys(all).filter((n) => !/^(file|link|workspace|git|https?|github)[:+]/.test(all[n]));
};

function addedSince(ref) {
  process.chdir(git("rev-parse", "--show-toplevel").trim());
  const base = ref
    ? git("merge-base", ref, "HEAD").trim()
    : execFileSync("bash", ["-c", ". scripts/lib.sh; base_commit"], { encoding: "utf8" }).trim();
  const files = git("ls-files", "--cached", "--others", "--exclude-standard", "package.json", "*/package.json");
  const added = [];
  for (const file of new Set(files.split("\n").filter(Boolean))) {
    if (!existsSync(file)) continue;
    let before = [];
    try { before = registryDeps(git("show", `${base}:${file}`)); } catch { /* new file */ }
    added.push(...registryDeps(readFileSync(file, "utf8")).filter((n) => !before.includes(n)));
  }
  return added;
}

const args = process.argv.slice(2);
const npmrc = existsSync(".npmrc") ? readFileSync(".npmrc", "utf8") : "";
// Packages from your own private registry are not on npm, and that is fine.
const isPrivate = (name) => name.startsWith("@") && npmrc.includes(`${name.split("/")[0]}:registry`);
const names = [...new Set(args[0] === "--names" ? args.slice(1) : addedSince(args[0]))].filter((n) => !isPrivate(n));

async function check(name) {
  const path = name.replace("/", "%2F");
  try {
    const res = await fetch(`${registry}/${path}`, { signal: AbortSignal.timeout(10_000) });
    if (res.status === 404) return `FAIL ${name}: no such package on npm. It was probably invented; do not install it.`;
    if (!res.ok) throw new Error(`npm answered ${res.status}`);
    const ageDays = (Date.now() - Date.parse((await res.json()).time.created)) / 864e5;
    const dl = await fetch(`${downloads}/${path}`, { signal: AbortSignal.timeout(10_000) });
    const weekly = dl.ok ? (await dl.json()).downloads : null;
    const doubts = [];
    if (ageDays < 30) doubts.push(`only ${Math.floor(ageDays)} days old`);
    if (weekly !== null && weekly < 1000) doubts.push(`only ${weekly} downloads last week`);
    return doubts.length ? `WARN ${name}: ${doubts.join(", ")}. Confirm it is the package you meant.` : `ok   ${name}`;
  } catch (err) {
    return `WARN ${name}: could not check (${err.message}).`;
  }
}

const results = await Promise.all(names.map(check));
console.log(results.length ? results.join("\n") : "No new npm packages.");
process.exitCode = results.some((r) => r.startsWith("FAIL")) ? 1 : 0;
