#!/usr/bin/env bash
# PostToolUse hook for Edit|Write: format the edited file with the repo's
# formatter when it is installed. Never fails the edit.
set -u
file=$(jq -r '.tool_input.file_path // empty' 2>/dev/null) || exit 0
[ -n "$file" ] && [ -f "$file" ] || exit 0
case "$file" in
  *.go)
    command -v gofmt >/dev/null && gofmt -s -w "$file" ;;
  *.tf|*.tfvars|*.tftest.hcl)
    command -v terraform >/dev/null && terraform fmt "$file" >/dev/null ;;
esac
exit 0
