#!/usr/bin/env bash
# PreToolUse hook for Bash: block commands that change live infrastructure.
# Backs up the permission deny rules, which match command text only and miss
# forms like `terraform -chdir=x apply` or `sh -c "helm upgrade ..."`.
# Exit 2 blocks the call and shows stderr to Claude.
set -u
cmd=$(jq -r '.tool_input.command // empty' 2>/dev/null) || exit 0
[ -z "$cmd" ] && exit 0

# Start of a command: line start, or after ; & | ( ` $( or a quote.
start='(^|[;&|(`"'"'"'][[:space:]]*|\$\([[:space:]]*)'
# Optional path prefix, e.g. /opt/homebrew/bin/
bin='([^[:space:]]*/)?'
# Flags between the binary and the subcommand, e.g. -chdir=foo
flags='([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*'

block() {
  echo "Blocked by .claude/hooks/guard-infra-commands.sh: $1" >&2
  echo "Plans and applies run through Terraform Cloud or Atlantis; cluster changes run through Argo CD/Kargo; Vault changes go through Terraform or the service. Ask the human to run it if it is truly needed." >&2
  exit 2
}

check() { printf '%s' "$cmd" | grep -Eq "$1"; }

check "${start}${bin}(terraform|tofu|terragrunt)${flags}[[:space:]]+(apply|destroy|import|force-unlock|taint|untaint|refresh|state[[:space:]]+(rm|mv|push|replace-provider))([[:space:]]|\$)" \
  && block "terraform command that changes state"
check "${start}${bin}terraform${flags}[[:space:]]+workspace[[:space:]]+(delete|new|select)" \
  && block "terraform workspace change"
check "${start}${bin}helm${flags}[[:space:]]+(install|upgrade|uninstall|delete|rollback)([[:space:]]|\$)" \
  && block "helm release change"
check "${start}${bin}kubectl${flags}[[:space:]]+(apply|create|delete|edit|patch|replace|scale|annotate|label|drain|cordon|rollout[[:space:]]+(restart|undo))([[:space:]]|\$)" \
  && block "kubectl change to a cluster"
check "${start}${bin}vault${flags}[[:space:]]+(write|delete|patch|operator|policy[[:space:]]+(write|delete)|auth[[:space:]]+(enable|disable|tune)|secrets[[:space:]]+(enable|disable|move|tune)|kv[[:space:]]+(put|patch|delete|destroy|undelete|rollback|metadata[[:space:]]+(put|patch|delete))|token[[:space:]]+(create|revoke)|lease[[:space:]]+revoke)([[:space:]]|\$)" \
  && block "vault write to a live cluster"
check "${start}${bin}aws${flags}[[:space:]]+[a-z0-9-]+[[:space:]]+(put-|delete-|create-|update-|attach-|detach-|modify-|terminate-|run-instances|schedule-key-deletion|rm([[:space:]]|$))" \
  && block "AWS write API call"
exit 0
