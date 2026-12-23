#!/usr/bin/env bash
# Install the shared Claude Code guardrails into a repository or workspace:
# settings.json (deny rules + hooks), hook scripts, and converted Cursor
# rules/skills. Does not touch CLAUDE.md. Refuses to overwrite an existing
# settings.json unless --force is given.
# Usage: install-into-repo.sh [--force] <dir>
set -euo pipefail
force=0; [ "${1:-}" = "--force" ] && { force=1; shift; }
dest=${1:?usage: install-into-repo.sh [--force] <dir>}
here=$(cd "$(dirname "$0")/.." && pwd)

mkdir -p "$dest/.claude/hooks"
cp "$here"/hooks/*.sh "$dest/.claude/hooks/"
chmod +x "$dest"/.claude/hooks/*.sh

if [ -f "$dest/.claude/settings.json" ] && [ $force -eq 0 ]; then
  echo "kept:  $dest/.claude/settings.json (exists; merge settings.template.json by hand or use --force)"
else
  cp "$here/settings.template.json" "$dest/.claude/settings.json"
  echo "wrote: $dest/.claude/settings.json"
fi
"$here/scripts/sync-cursor-rules.sh" "$dest"
