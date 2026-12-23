#!/usr/bin/env bash
# Convert a repo's .cursor/rules/*.mdc into Claude Code path-scoped rules
# (.claude/rules/*.md) and symlink .cursor/skills/* into .claude/skills/.
# The .cursor files stay the source of truth; rerun this after editing them.
# Usage: sync-cursor-rules.sh <repo-dir>
set -euo pipefail
repo=${1:?usage: sync-cursor-rules.sh <repo-dir>}
cd "$repo"

if [ -d .cursor/rules ]; then
  mkdir -p .claude/rules
  rm -f .claude/rules/*.cursor.md
  for mdc in .cursor/rules/*.mdc; do
    [ -e "$mdc" ] || continue
    name=$(basename "$mdc" .mdc)
    out=".claude/rules/$name.cursor.md"
    awk -v src="$mdc" '
      NR==1 && $0=="---" { infm=1; next }
      infm && $0=="---"  {
        infm=0
        print "---"
        if (globs != "") {
          print "paths:"
          n=split(globs, g, ",")
          for (i=1;i<=n;i++){ gsub(/^[ \t]+|[ \t]+$/, "", g[i]); if (g[i]!="") printf "  - \"%s\"\n", g[i] }
        }
        print "---"
        print ""
        printf "<!-- Generated from %s by ClaudeAgents/claude-code/scripts/sync-cursor-rules.sh. Edit the .mdc, then rerun the script. -->\n\n", src
        next
      }
      infm && /^globs:/ { sub(/^globs:[ \t]*/, ""); globs=$0; next }
      infm { next }
      { print }
    ' "$mdc" > "$out"
    echo "rule:  $out"
  done
fi

if [ -d .cursor/skills ]; then
  mkdir -p .claude/skills
  for dir in .cursor/skills/*/; do
    name=$(basename "$dir")
    [ -f "$dir/SKILL.md" ] || continue
    link=".claude/skills/$name"
    if [ -e "$link" ] && [ ! -L "$link" ]; then echo "skip:  $link exists and is not a symlink"; continue; fi
    ln -sfn "../../.cursor/skills/$name" "$link"
    echo "skill: $link -> ../../.cursor/skills/$name"
  done
fi
