#!/usr/bin/env bash
# install.sh [project-folder] — Adds the factory to a new or existing project. Safe to run again to update.
#   --dry-run   show what would happen and change nothing
# install.sh --global    — Adds only the "software-factory" skill to your own Claude Code (and Pi Roam, if you have it), so you can say
#                          "set up the software factory here" in any project. No project is changed.
#
# Your own files are never overwritten: AGENTS.md, CLAUDE.md, .gitignore and settings are added to, not replaced.
# Kit-owned files (scripts, hooks, agents, skills) are updated.

set -euo pipefail
KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "${1:-}" = --global ]; then
  add_link() {
    local link="$1/software-factory"
    if [ -e "$link" ] || [ -L "$link" ]; then
      [ -L "$link" ] || { echo "You already have your own skill at $link. Move it away first." >&2; exit 1; }
      rm "$link"
    fi
    mkdir -p "$1"
    ln -s "$KIT/global/software-factory" "$link"
  }
  add_link "$HOME/.claude/skills"
  if [ -d "$HOME/.config/pi" ] || [ -d "$HOME/Library/Application Support/Pi" ]; then
    add_link "$HOME/.config/pi/skills"
    echo "Added to Pi Roam too."
  fi
  echo "Installed. Keep this folder where it is: $KIT"
  echo "Open a new session in any project and say: Set up the software factory here."
  exit 0
fi
DRY=0; DEST="."
for a in "$@"; do case "$a" in --dry-run) DRY=1 ;; *) DEST="$a" ;; esac; done
[ -d "$DEST" ] || { echo "No such folder: $DEST" >&2; exit 1; }
DEST="$(cd "$DEST" && pwd)"
[ "$DEST" != "$KIT" ] || { echo "That is the kit itself. Give the folder of your own project." >&2; exit 1; }
command -v node >/dev/null 2>&1 || { echo "Node.js is needed. Install the LTS version from https://nodejs.org and try again." >&2; exit 1; }

say() { echo "  $1"; }
put() { # copy one kit-owned file
  local f="$1"
  if [ -e "$DEST/$f" ] && cmp -s "$KIT/$f" "$DEST/$f"; then return; fi
  if [ -e "$DEST/$f" ]; then say "update  $f"; else say "add     $f"; fi
  [ $DRY = 1 ] || { mkdir -p "$(dirname "$DEST/$f")"; cp -p "$KIT/$f" "$DEST/$f"; }
}
put_new() { if [ -e "$DEST/$1" ]; then say "keep    $1 (yours)"; else put "$1"; fi; }
append() { # append <file> <marker> <text>
  if grep -Fq "$2" "$DEST/$1" 2>/dev/null; then return; fi
  say "extend  $1"
  [ $DRY = 1 ] || printf '\n%s\n' "$3" >> "$DEST/$1"
}

echo "Installing the AI Software Factory into $DEST"
cd "$KIT"
find .claude/agents .claude/hooks .claude/skills .codex/agents scripts .githooks .semgrep -type f ! -name .DS_Store | sort | while IFS= read -r f; do put "$f"; done
# Agents and skills the kit no longer has. Removed only if you never edited them.
for n in architect builder explorer debugger verifier data-migration-guard code-reviewer security-auditor; do
  OLD="${OLD:-} .claude/agents/$n.md .codex/agents/$n.toml"
done
for n in ponytail-lean pstack-principles; do OLD="$OLD .claude/skills/$n/SKILL.md"; done
for f in $OLD; do
  [ -f "$DEST/$f" ] || continue
  if git log --all --format=%H -- "$f" 2>/dev/null | while read -r c; do git rev-parse -q --verify "$c:$f" || true; done | grep -qx "$(git hash-object --no-filters "$DEST/$f")"; then
    say "remove  $f (no longer used)"
    if [ $DRY = 0 ]; then rm "$DEST/$f"; rmdir "$(dirname "$DEST/$f")" 2>/dev/null || true; fi
  else say "keep    $f (you changed it; the kit no longer uses it)"; fi
done
put .codex/hooks.json
put .factory/README.md
for f in .codex/config.toml .factory/debt-ledger.md .github/workflows/factory-ci.yml .github/CODEOWNERS .mcp.json .env.example; do put_new "$f"; done

if [ -L "$DEST/.agents/skills" ] || [ -d "$DEST/.agents/skills" ]; then :; else
  say "add     .agents/skills (so Codex finds the skills)"
  [ $DRY = 1 ] || { mkdir -p "$DEST/.agents"; ln -s ../.claude/skills "$DEST/.agents/skills"; }
fi

if [ ! -e "$DEST/AGENTS.md" ] || grep -q '^# AGENTS.md — Factory Rules' "$DEST/AGENTS.md"; then put AGENTS.md
else
  if ! cmp -s AGENTS.md "$DEST/.factory/FACTORY.md"; then say "add     .factory/FACTORY.md"; [ $DRY = 1 ] || cp AGENTS.md "$DEST/.factory/FACTORY.md"; fi
  append AGENTS.md ".factory/FACTORY.md" "## AI Software Factory
Read \`.factory/FACTORY.md\` before any work and follow it. Where it conflicts with this file, this file wins."
fi
if [ ! -e "$DEST/CLAUDE.md" ]; then put CLAUDE.md
else
  if [ -e "$DEST/.factory/FACTORY.md" ]; then append CLAUDE.md "@.factory/FACTORY.md" "@.factory/FACTORY.md"
  else append CLAUDE.md "@AGENTS.md" "@AGENTS.md"; fi
fi
if [ ! -e "$DEST/.gitignore" ]; then put .gitignore
else for line in ".env" ".env.*" "!.env.example" ".factory/runs/"; do
  grep -Fxq -- "$line" "$DEST/.gitignore" || { say "extend  .gitignore ($line)"; [ $DRY = 1 ] || printf '\n%s\n' "$line" >> "$DEST/.gitignore"; }
done; fi

DRY=$DRY node - "$KIT/.claude/settings.json" "$DEST/.claude/settings.json" <<'JS'
const fs = require("fs"), path = require("path");
const [src, dst] = process.argv.slice(2);
const kit = JSON.parse(fs.readFileSync(src, "utf8"));
const old = fs.existsSync(dst) ? fs.readFileSync(dst, "utf8") : null;
let mine;
try { mine = old ? JSON.parse(old) : {}; }
catch { console.error("  STOP    .claude/settings.json is not valid JSON. Fix it, then run this again."); process.exit(1); }
const out = { ...mine, $schema: mine.$schema ?? kit.$schema, permissions: { ...mine.permissions }, hooks: { ...mine.hooks } };
for (const k of ["allow", "ask", "deny"]) out.permissions[k] = [...new Set([...(mine.permissions?.[k] ?? []), ...kit.permissions[k]])];
for (const [event, groups] of Object.entries(kit.hooks)) {
  const ours = (g) => g.hooks?.some((h) => groups.some((k) => k.hooks[0].command === h.command));
  out.hooks[event] = [...(mine.hooks?.[event] ?? []).filter((g) => !ours(g)), ...groups];
}
const text = JSON.stringify(out, null, 2) + "\n";
if (text !== old) {
  console.log(`  ${old ? "extend " : "add    "} .claude/settings.json`);
  if (process.env.DRY !== "1") { fs.mkdirSync(path.dirname(dst), { recursive: true }); fs.writeFileSync(dst, text); }
}
JS

if [ $DRY = 1 ]; then echo "Dry run: nothing was changed."; exit 0; fi
echo "Installed. Setting up..."
cd "$DEST" && ./scripts/bootstrap.sh || true
