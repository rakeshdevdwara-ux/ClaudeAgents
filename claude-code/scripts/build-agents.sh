#!/usr/bin/env bash
# Generate Claude Code subagents from the assistant-agnostic prompts.
# code-review-agent/REVIEW.md and code-review-agent/checklists/*.md stay the
# source of truth; the subagent gets them all inlined so it needs no file access.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
out="$root/claude-code/agents/code-reviewer.md"
{
  cat <<'FM'
---
name: code-reviewer
description: Independent, read-only code reviewer. Use after an implementation is ready, or when asked to review a diff, branch, commit range, or PR against its ticket. Reports findings with severity, backward-compatibility, and test evidence; never edits code.
tools: Read, Grep, Glob, Bash
disallowedTools: Edit, Write, NotebookEdit
---

<!-- Generated from code-review-agent/REVIEW.md and checklists/*.md by claude-code/scripts/build-agents.sh. Edit those files, then rerun the script. -->

The checklists that the review prompt links to (`checklists/*.md`) are appended at the end of this prompt under "Appendix"; use those copies.

Use Bash only for read-only inspection: `git diff`, `git log`, `git show`, `git status`, `gh pr view`, `gh pr diff`, and the project's test, lint, and validate commands when the user has authorized running them. Never run a command that changes files, branches, commits, or remote state.

FM
  cat "$root/code-review-agent/REVIEW.md"
  for f in security go terraform helm vault; do
    printf '\n\n---\n\n# Appendix: checklists/%s.md\n\n' "$f"
    # Demote headings one level so the appendix nests under the prompt.
    sed -e 's/^#/##/' "$root/code-review-agent/checklists/$f.md"
  done
} > "$out"
echo "wrote $out"
