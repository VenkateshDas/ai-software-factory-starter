#!/usr/bin/env bash
# install.sh — Adds the software factory to one project, or updates it. Without --yes it only shows a preview. No network.

set -euo pipefail
usage() { cat <<'EOF'
Usage: install.sh [--yes] [project-folder]

Adds the AI Software Factory to a new or existing project (default: the current folder).
Run it again to update. Your own files are added to, never replaced.

  (no option)  preview: list what would change and change nothing. --dry-run does the same
  --yes        install. Only after the owner of the project saw the preview and agreed
  --help       show this

Exit codes: 0 done, 1 could not install (the message says why), 2 wrong option
EOF
}
SKILL="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KIT="$SKILL/assets/project"
DRY=1; YES=0; DEST="."; FOLDERS=0
for a in "$@"; do case "$a" in
  --dry-run) YES=-9 ;;
  --yes) YES=$((YES + 1)) ;;
  -h|--help) usage; exit 0 ;;
  -*) echo "Unknown option: $a" >&2; usage >&2; exit 2 ;;
  *) DEST="$a"; FOLDERS=$((FOLDERS + 1)) ;;
esac; done
[ $YES -le 0 ] || DRY=0 # --dry-run wins over --yes
[ $FOLDERS -le 1 ] || { echo "Give one project folder. If its name has spaces, put it in quotes." >&2; exit 2; }
[ -f "$KIT/AGENTS.md" ] || { echo "This copy of the skill is incomplete ($KIT is missing). Install the skill again." >&2; exit 1; }
[ -d "$DEST" ] || { echo "No such folder: $DEST" >&2; exit 1; }
DEST="$(cd -P "$DEST" && pwd)"
case "$DEST/" in "$SKILL/"*) echo "That is the skill itself. Give the folder of your own project." >&2; exit 1 ;; esac
[ ! -f "$DEST/skills/software-factory/assets/retired-files.txt" ] || { echo "That is the kit's own repository. Give the folder of your own project." >&2; exit 1; }
[ "$DEST" != "$(cd -P "$HOME" 2>/dev/null && pwd)" ] || { echo "That is your home folder. Give the folder of one project." >&2; exit 1; }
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

if [ $DRY = 1 ]; then echo "Preview: what the AI Software Factory would change in $DEST"
else echo "Installing the AI Software Factory into $DEST"; fi
cd "$KIT"
find .claude/agents .claude/hooks .claude/skills .codex/agents scripts .githooks .semgrep -type f ! -name .DS_Store | sort | while IFS= read -r f; do put "$f"; done
# Files older versions installed. Removed only if you never edited them.
while read -r f _; do
  case "$f" in ''|'#'*) continue ;; esac
  [ -f "$DEST/$f" ] || continue
  if grep -Fqx "$f $(git hash-object --no-filters "$DEST/$f")" "$SKILL/assets/retired-files.txt"; then
    say "remove  $f (no longer used)"
    if [ $DRY = 0 ]; then rm "${DEST:?}/${f:?}"; rmdir "$(dirname "$DEST/$f")" 2>/dev/null || true; fi
  else say "keep    $f (you changed it; the kit no longer uses it)"; fi
done <<< "$(awk '!seen[$1]++' "$SKILL/assets/retired-files.txt")"
put .codex/hooks.json
put .factory/README.md
for f in .codex/config.toml .factory/debt-ledger.md .github/workflows/factory-ci.yml .github/CODEOWNERS .mcp.json .env.example; do put_new "$f"; done

# Codex and other tools look in .agents/skills. One link per skill, so skills already there keep working.
if [ ! -L "$DEST/.agents/skills" ]; then
  for d in .claude/skills/*/; do
    n="$(basename "$d")"; l="$DEST/.agents/skills/$n"
    if [ -e "$l" ] || [ -L "$l" ]; then continue; fi
    say "add     .agents/skills/$n (link)"
    [ $DRY = 1 ] || { mkdir -p "$DEST/.agents/skills"; ln -s "../../.claude/skills/$n" "$l"; }
  done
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

if [ $DRY = 1 ]; then
  cat <<EOF

Nothing was changed. This was only a preview.
AGENT: STOP HERE. Tell the user in plain words what this would add, ask "Shall I go ahead?", and end your reply.
Asking you to set it up was not that yes: they had not seen this yet. After they answer yes, run it again with --yes.
EOF
  exit 0
fi
echo "Installed. Setting up..."
cd "$DEST" && bash ./scripts/bootstrap.sh || true
