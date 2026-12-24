#!/usr/bin/env bash
# scripts/sync-codex.sh [--check] — Writes .codex/agents/*.toml from .claude/agents/*.md, so both tools share one source.
# --check only reports whether the copies are up to date.

set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
CHECK=0
if [ "${1:-}" = "--check" ]; then CHECK=1; fi
mkdir -p .codex/agents
STALE=0
for src in .claude/agents/*.md; do
  name="$(basename "$src" .md)"
  out=".codex/agents/$name.toml"
  field() { awk -v k="$1" '/^---$/{n++; next} n==1 && index($0, k ": ")==1 {print substr($0, length(k)+3)}' "$src"; }
  skills="$(awk '/^---$/{n++; next} n==1 && /^  - /{print $2}' "$src" | paste -sd, - | sed 's/,/, /g')"
  effort=medium
  case "$(field model)" in opus|inherit) effort=high ;; haiku) effort=low ;; esac
  new="$(
    echo "# Generated from $src by scripts/sync-codex.sh. Edit that file instead."
    printf 'name = "%s"\n' "$name"
    printf 'description = "%s"\n' "$(field description | sed 's/\\/\\\\/g; s/"/\\"/g')"
    printf 'model_reasoning_effort = "%s"\n' "$effort"
    printf "developer_instructions = '''\n"
    if [ -n "$skills" ]; then printf 'Read these skills first (.claude/skills/<name>/SKILL.md): %s.\n' "$skills"; fi
    awk 'n>=2; /^---$/{n++}' "$src"
    printf "'''\n"
  )"
  if [ "$new" != "$(cat "$out" 2>/dev/null)" ]; then
    if [ $CHECK = 1 ]; then echo "Out of date: $out"; STALE=1; else printf '%s\n' "$new" > "$out"; echo "Wrote $out"; fi
  fi
done
if [ $STALE = 1 ]; then echo "Run ./scripts/sync-codex.sh"; exit 1; fi
