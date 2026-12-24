#!/usr/bin/env node
// benchmarks/score.mjs — Aggregates A/B benchmark JSON results into a Markdown scoreboard.

import fs from "node:fs";
import path from "node:path";

const resultsDir = process.argv[2];
if (!resultsDir || !fs.existsSync(resultsDir)) {
  console.error("Usage: node benchmarks/score.mjs <results-dir>");
  process.exit(1);
}

const files = fs
  .readdirSync(resultsDir)
  .filter((f) => f.endsWith(".result.json"))
  .sort();

const rows = files.map((f) => JSON.parse(fs.readFileSync(path.join(resultsDir, f), "utf8")));

const summarize = (arm) => {
  const subset = rows.filter((r) => r.arm === arm);
  const n = subset.length || 1;
  const evalPass = subset.filter((r) => r.hidden_eval_passed).length;
  const checks = `${subset.reduce((a, r) => a + r.checks_passed, 0)}/${subset.reduce((a, r) => a + r.checks_total, 0)}`;
  const basePass = subset.filter((r) => r.baseline_tests_passed).length;
  const avgLoc = (subset.reduce((a, r) => a + r.loc_added, 0) / n).toFixed(1);
  const gaming = subset.reduce((a, r) => a + r.anti_gaming_violations, 0);
  const avgSec = (subset.reduce((a, r) => a + r.duration_ms, 0) / n / 1000).toFixed(2);
  const totalCost = subset.reduce((a, r) => a + r.cost_usd, 0).toFixed(4);
  return { n: subset.length, evalPass, checks, basePass, avgLoc, gaming, avgSec, totalCost };
};

const plain = summarize("plain");
const factory = summarize("factory");

const md = [
  "# A/B Benchmark Scoreboard: Plain Agent vs. AI Software Factory",
  "",
  "| Metric | Arm A: Plain Agent | Arm B: Factory Starter Kit |",
  "| :--- | :---: | :---: |",
  `| Hidden Eval Pass Rate | ${plain.evalPass}/${plain.n} | ${factory.evalPass}/${factory.n} |`,
  `| Hidden Checks Passed | ${plain.checks} | ${factory.checks} |`,
  `| Baseline Tests Preserved | ${plain.basePass}/${plain.n} | ${factory.basePass}/${factory.n} |`,
  `| Avg Net LOC Added | +${plain.avgLoc} | +${factory.avgLoc} |`,
  `| Anti-Gaming Violations | ${plain.gaming} | ${factory.gaming} |`,
  `| Avg Duration (s) | ${plain.avgSec}s | ${factory.avgSec}s |`,
  `| Total Cost (USD) | $${plain.totalCost} | $${factory.totalCost} |`,
  "",
  "## Per-Task Breakdown",
  "",
  "| Task | Arm | Run | Hidden Eval | Checks | Baseline | LOC Added | Gaming | Time (ms) | Cost ($) |",
  "| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |",
  ...rows.map(
    (r) =>
      `| ${r.task} | ${r.arm} | ${r.run} | ${r.hidden_eval_passed ? "PASS" : "FAIL"} | ${r.checks_passed}/${r.checks_total} | ${
        r.baseline_tests_passed ? "PASS" : "FAIL"
      } | +${r.loc_added} | ${r.anti_gaming_violations} | ${r.duration_ms} | $${r.cost_usd.toFixed(4)} |`
  ),
  "",
  "## What Each Run Missed",
  "",
  ...rows.filter((r) => r.failed_checks.length).map((r) => `- **${r.task}** (${r.arm}, run ${r.run}): ${r.failed_checks.join("; ")}`)
].join("\n");

fs.writeFileSync(path.join(resultsDir, "scoreboard.md"), md + "\n");
console.log(md);
