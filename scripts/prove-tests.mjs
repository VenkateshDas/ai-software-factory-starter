#!/usr/bin/env node
// scripts/prove-tests.mjs — Would the tests notice if this change broke?
//   1. Takes the change out and keeps the tests: they must fail.
//   2. Breaks each rule the change added, one at a time: a test must fail for each. A rule is an `if`,
//      or a comparison, "and" or "or" outside one, such as `return n.ownerId === user.id`.
// Works on a throwaway copy. Your files are never touched.
//   PROVE_SECONDS=60       stop starting new trials after this long (what was left out is reported)
//   PROVE_TEST_CMD="..."   how to run the tests, when it cannot be worked out
// Exit: 0 proven, 1 something no test notices, 2 could not check.
import { execFileSync, spawn } from "node:child_process";
import { copyFileSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readFileSync, readlinkSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, extname, join } from "node:path";

const git = (...args) => execFileSync("git", args, { encoding: "utf8", maxBuffer: 1e8, stdio: ["ignore", "pipe", "ignore"] });
const paths = (...args) => git(...args, "-z").split("\0").filter(Boolean);
process.chdir(git("rev-parse", "--show-toplevel").trim());
const started = Date.now();
const budgetMs = Number(process.env.PROVE_SECONDS ?? 60) * 1000;
const copy = realpathSync(mkdtempSync(join(tmpdir(), "prove-")));
const finish = (code, message) => {
  console.log(message);
  rmSync(copy, { recursive: true, force: true });
  process.exit(code);
};

const JS = /^\.([mc]?[jt]s|[jt]sx|vue|svelte)$/;
const CODE = /\.([mc]?[jt]s|[jt]sx|vue|svelte|py|go|rs|rb|php|java|kt|swift|cs|sql)$/;
const TEST = /(^|\/)(tests?|__tests__|specs?|e2e)\/|\.(test|spec)\.|(^|\/)test_|_test\./;
const KIT = /^(scripts|\.claude|\.codex|\.agents|\.githooks|\.factory|\.github|\.semgrep)\//;

const base = process.argv[2] ?? JSON.parse(execFileSync("./scripts/classify-diff.sh", { encoding: "utf8" })).base_sha;
const untracked = paths("ls-files", "-o", "--exclude-standard");
const changed = [...new Set([...paths("diff", "--name-only", "--no-renames", base), ...untracked])];
const source = changed.filter((f) => CODE.test(f) && !TEST.test(f) && !KIT.test(f));
if (!source.length) finish(0, "NOTHING TO PROVE: no app code changed.");

function testCommand() {
  if (process.env.PROVE_TEST_CMD) return process.env.PROVE_TEST_CMD;
  if (existsSync("package.json") && JSON.parse(readFileSync("package.json", "utf8")).scripts?.test) {
    const lock = { "pnpm-lock.yaml": "pnpm", "yarn.lock": "yarn", "bun.lockb": "bun", "bun.lock": "bun" };
    return `${lock[Object.keys(lock).find((f) => existsSync(f))] ?? "npm"} run test`;
  }
  if (existsSync("pyproject.toml") || existsSync("requirements.txt") || existsSync("pytest.ini")) {
    return existsSync(".venv/bin/python") ? `"${process.cwd()}/.venv/bin/python" -m pytest -q -x` : "python3 -m pytest -q -x";
  }
  if (existsSync("go.mod")) return "go test ./...";
  if (existsSync("Cargo.toml")) return "cargo test --quiet";
  return null;
}
const command = testCommand();
if (!command) finish(2, "COULD NOT CHECK: no test command found. Set PROVE_TEST_CMD.");

for (const f of [...paths("ls-files"), ...untracked]) {
  if (!existsSync(f)) continue;
  mkdirSync(dirname(join(copy, f)), { recursive: true });
  // Copied by hand: cpSync treats links to folders differently from one Node version to the next.
  if (lstatSync(f).isSymbolicLink()) symlinkSync(readlinkSync(f), join(copy, f));
  else if (lstatSync(f).isFile()) copyFileSync(f, join(copy, f));
}
if (existsSync("node_modules")) symlinkSync(realpathSync("node_modules"), join(copy, "node_modules"));

let limitMs = 300_000;
const testsPass = () =>
  new Promise((resolve) => {
    // Its own process group, so a hung server or worker is stopped too.
    const child = spawn(command, { cwd: copy, shell: true, detached: true, stdio: "ignore", env: { ...process.env, CI: "1" } });
    const timer = setTimeout(() => process.kill(-child.pid, "SIGKILL"), limitMs);
    child.on("close", (code) => {
      clearTimeout(timer);
      resolve(code === 0);
    });
  });

const t0 = Date.now();
if (!(await testsPass())) finish(2, `COULD NOT CHECK: "${command}" does not pass in a clean copy. Run ./scripts/verify.sh first. It may also need files git ignores.`);
limitMs = Math.max(10_000, (Date.now() - t0) * 5);

const put = (f, text) => (text === null ? rmSync(join(copy, f), { force: true }) : writeFileSync(join(copy, f), text));
const now = new Map(source.map((f) => [f, existsSync(f) ? readFileSync(f, "utf8") : null]));
const before = (f) => {
  try {
    return git("show", `${base}:${f}`);
  } catch {
    return null;
  }
};
for (const f of source) put(f, before(f));
const passesWithout = await testsPass();
for (const [f, text] of now) put(f, text);
if (passesWithout) finish(1, "NOT PROVEN: the tests pass even without this change. Write one that fails without it.");

function addedLines(f) {
  if (untracked.includes(f)) return now.get(f).split("\n").map((_, i) => i + 1);
  return [...git("diff", "-U0", "--no-renames", base, "--", f).matchAll(/^@@ -\S+ \+(\d+)(?:,(\d+))? @@/gm)].flatMap(([, from, n = "1"]) =>
    Array.from({ length: Number(n) }, (_, i) => Number(from) + i)
  );
}

// Returns the file with the `if` on this line never taken, or null when there is none.
function switchedOff(f, text, line) {
  const lines = text.split("\n");
  const at = lines.slice(0, line - 1).join("\n").length + (line > 1 ? 1 : 0);
  if (extname(f) === ".py") {
    const m = /^(\s*(?:el)?if )(.+?)(:\s*(?:(?:return|raise|continue|break|pass)\b.*|#.*)?)$/.exec(lines[line - 1]);
    return m && text.slice(0, at) + `${m[1]}False and (${m[2]})${m[3]}` + text.slice(at + m[0].length);
  }
  if (!JS.test(extname(f)) || /^\s*(\/\/|\*)/.test(lines[line - 1])) return null;
  const m = /\bif \(|\bif\(/.exec(lines[line - 1]);
  if (!m) return null;
  const open = at + m.index + m[0].length;
  let depth = 1;
  let quote = "";
  for (let i = open; i < Math.min(text.length, open + 2000); i++) {
    const c = text[i];
    if (quote) {
      if (c === "\\") i++;
      else if (c === quote) quote = "";
    } else if (c === '"' || c === "'" || c === "`") quote = c;
    else if (c === "(") depth++;
    else if (c === ")" && --depth === 0) return `${text.slice(0, open)}false && (${text.slice(open, i)})${text.slice(i)}`;
  }
  return null;
}

// The other rules on this line: flips one comparison, "and" or "or" at a time. Text in quotes is left alone.
function flipped(f, text, line) {
  const ext = extname(f);
  const lines = text.split("\n");
  const code = lines[line - 1];
  const py = ext === ".py";
  if (!(py || JS.test(ext)) || /^\s*(\/\/|\*|#|import\b|from\b)/.test(code)) return [];
  const swaps = py
    ? { "==": "!=", "!=": "==", ">=": "<", "<=": ">", " and ": " or ", " or ": " and " }
    : { "===": "!==", "!==": "===", "==": "!=", "!=": "==", ">=": "<", "<=": ">" };
  if (!py && !/x$|vue|svelte/.test(ext)) Object.assign(swaps, { "&&": "||", "||": "&&" }); // on pages these are layout
  const bare = code.replace(/(["'`])(?:\\.|(?!\1).)*\1/g, (s) => " ".repeat(s.length)).replace(py ? /#.*$/ : /\/\/.*$/, "");
  const found = [...bare.matchAll(py ? /[=!]=|[<>]=| and | or /g : /[=!]==?|[<>]=|&&|\|\|/g)].filter((m) => swaps[m[0]]);
  return found.slice(0, 3).map((m) => {
    const out = [...lines];
    out[line - 1] = code.slice(0, m.index) + swaps[m[0]] + code.slice(m.index + m[0].length);
    return out.join("\n");
  });
}

const trials = [...now].flatMap(([f, text]) =>
  text === null ? [] : addedLines(f).flatMap((line) => {
    const off = switchedOff(f, text, line);
    const code = text.split("\n")[line - 1].trim().slice(0, 110);
    return (off ? [off] : flipped(f, text, line)).map((broken) => ({ f, line, broken, code }));
  })
);
const missed = [];
let tried = 0;
let unnoticed = 0;
for (const { f, line, broken, code } of trials) {
  if (Date.now() - started > budgetMs) break;
  put(f, broken);
  if (await testsPass()) {
    unnoticed++;
    const where = `  ${f}:${line}  ${code}`;
    if (!missed.includes(where)) missed.push(where);
  }
  put(f, now.get(f));
  tried++;
}

const left = trials.length - tried;
const notes = [
  "The tests fail without this change.",
  `Conditions switched off: ${tried}. Noticed by a test: ${tried - unnoticed}.`,
  ...(left ? [`NOT CHECKED: ${left} more, out of time. Raise PROVE_SECONDS to finish.`] : []),
  ...(source.some((f) => !JS.test(extname(f)) && extname(f) !== ".py") ? ["NOT CHECKED: single conditions, for languages other than JavaScript, TypeScript and Python."] : [])
].join("\n");
if (missed.length) finish(1, `${notes}\nNO TEST NOTICES when these are switched off:\n${missed.join("\n")}\nFor each: write a test that fails without it, or delete the condition if nothing needs it.`);
if (!trials.length) finish(0, "PARTLY PROVEN: the tests fail without this change. It adds no rule this script can break, so check by hand that each promise has a test.");
finish(0, `PROVEN. ${notes}`);
