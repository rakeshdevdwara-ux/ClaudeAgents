# Agents

On-demand agents for software development: coding, code review, CI/CD, a review loop, and cross-repo release. The language guidance covers Go, Java, Python, TypeScript, Node.js, Terraform, Helm, and Vault.

## Engineering loop

A Jira ticket goes through implementation, independent review, fixes, and re-review before a human approves it. The coding and review agents run in separate sessions, so the reviewer never grades its own work. The [review-loop skill](review-loop/SKILL.md) runs the whole loop; each agent can also be used on its own.

```mermaid
flowchart TD
    J["Jira ticket<br/>acceptance criteria"] --> C1

    subgraph impl ["1 · Implement"]
        C1["Coding agent<br/>test-first: failing test per criterion,<br/>implement until green, refactor,<br/>opens the PR"]
    end

    C1 -->|"PR + exact SHA"| R1

    subgraph review ["2 · Review"]
        R1["Review agent<br/>reviews the diff against the ticket<br/>using the Go, Terraform, Helm,<br/>Vault, and security checklists"]
    end

    R1 -->|"one comment per finding"| C2

    subgraph fix ["3 · Address review comments"]
        C2["Coding agent<br/>decides each finding:<br/>Fix · Already addressed · Defer ·<br/>Disagree · Clarify<br/>fixes test-first, replies in each thread"]
    end

    C2 -->|"revised SHA"| R2

    subgraph rereview ["4 · Re-review"]
        R2["Review agent<br/>verifies each reply and fix<br/>on the revised SHA"]
    end

    R2 --> G{"All findings resolved<br/>and required checks green?"}
    G -->|"No — findings remain"| C2
    G -->|"No — CI failing"| CI["CI/CD agent<br/>diagnoses the failing check"]
    CI -->|"pipeline fix or<br/>code defect handed back"| C2
    G -->|"Yes"| H["Human approval<br/>approve · merge · deploy"]
```

| Step | Agent | Hands off |
| --- | --- | --- |
| 1. Implement | [Coding](coding-agent/SKILL.md) | Ticket, PR link, base SHA, candidate SHA, test-first evidence, validation results |
| 2. Review | [Code review](code-review-agent/REVIEW.md) | One finding per inline thread, reviewed SHA |
| 3. Address comments | [Coding](coding-agent/SKILL.md) | A decision and reply per finding, revised SHA |
| 4. Re-review | [Code review](code-review-agent/REVIEW.md) | A verdict per thread, remaining blockers |
| Failing checks | [CI/CD](cicd-agent/SKILL.md) | Root cause, pipeline fix or handoff to the coding agent |
| 5. Approve | Human | Approval, merge, deployment, thread resolution |

The agents never approve, merge, or deploy. The loop runs one re-review by default; further passes happen only when findings remain or the human asks.

## Code review

Use [the review prompt](code-review-agent/REVIEW.md) in Codex, Claude Code, Antigravity, or another assistant that accepts Markdown instructions. The same prompt works across projects and languages.

1. Open the target project in your assistant and attach or paste the review prompt. You can also tell the assistant to read it from an accessible copy of this repository.
2. Specify what to review and include the issue or acceptance criteria when available.
3. If the assistant cannot access the target checkout, paste the diff and relevant code or tests in the same conversation.

Example request:

> Use the attached review prompt to review my branch against main. The change should preserve the existing response format and add a new optional field. Inspect the relevant unit and integration tests and report your findings in chat.

The agent provides review comments and suggested fixes. Its report covers backward compatibility, language best practices, test evidence, and a final recommendation on a five-point scale.

The prompt loads a checklist for each stack in the diff. Attach the relevant checklists alongside `REVIEW.md` when using an assistant that cannot read this repository.

| Checklist | Standards it applies |
| --- | --- |
| [security.md](code-review-agent/checklists/security.md) — every review | OWASP Top 10, OWASP API Security Top 10, OWASP ASVS, CWE Top 25, NIST SSDF, SLSA, OpenSSF Scorecard, Twelve-Factor, Google SRE |
| [go.md](code-review-agent/checklists/go.md) | [Uber Go Style Guide](https://github.com/uber-go/guide/blob/master/style.md) section by section, Effective Go, Go Code Review Comments, `go vet`, `staticcheck`, `errcheck`, `revive`, race detector, `govulncheck` |
| [terraform.md](code-review-agent/checklists/terraform.md) | HashiCorp style guide and module structure, `moved` refactoring, Terraform tests, AWS IAM best practices, AWS Well-Architected Security, CIS AWS Foundations, tflint, Trivy, Checkov |
| [helm.md](code-review-agent/checklists/helm.md) | Helm chart best practices, Kubernetes Pod Security Standards (restricted), CIS Kubernetes Benchmark, NSA/CISA Kubernetes Hardening Guide, kubeconform, kube-linter |
| [vault.md](code-review-agent/checklists/vault.md) | Vault policies, production hardening, token and lease model, AWS/Kubernetes/JWT auth, database secrets engine, audit devices, Raft; OSS vs Enterprise limits |

## Coding

The [coding skill](coding-agent/SKILL.md) implements one ticket using the language, supported versions, and toolchain of the affected component. It also supports changes spanning multiple languages.

It works test-driven. For each acceptance criterion it writes a failing test, confirms it fails for the right reason, writes the smallest change that makes it pass, and refactors. Bug fixes start with a regression test that reproduces the bug, and the agent proves the test fails again when the fix is reverted. The PR carries a **Test-first evidence** table with the red and green runs, which the reviewer checks. [testing.md](coding-agent/testing.md) holds the per-stack rules for writing tests: Go table tests, `terraform test` with mocked providers, `helm unittest` suites, Vault policy assertions, and Python, TypeScript, and Java defaults.

Copy `coding-agent/SKILL.md` and `coding-agent/testing.md` into the target project at the path below. Keep `coding` as the installed skill folder name. Codex and Antigravity can share one project copy.

| Assistant | Path in the target project | On-demand invocation |
| --- | --- | --- |
| Codex | `.agents/skills/coding/` (`SKILL.md` + `testing.md`) | `$coding Implement issue #123.` |
| Claude Code | `.claude/skills/coding/` (`SKILL.md` + `testing.md`) | `/coding Implement issue #123.` |
| Antigravity | `.agents/skills/coding/` (`SKILL.md` + `testing.md`) | `/coding Implement issue #123.` |

[Codex skills](https://learn.chatgpt.com/docs/build-skills) · [Claude Code skills](https://code.claude.com/docs/en/skills) · [Antigravity skills](https://antigravity.google/docs/skills)

For another assistant, attach or paste the full [skill file](coding-agent/SKILL.md) as instructions. Give the assistant access to the target checkout and provide the ticket URL or its text. Specify the target branch and authorize publishing when you want a PR or MR opened or updated.

For independent review, give the review prompt the ticket and the resulting PR or exact commit range.

To address review feedback, provide the ticket and the PR or MR, or paste the review comments. For example:

> Use the coding skill to address the review comments on PR #42 against issue #123. Explain your decision for each comment and rerun the affected checks.

## CI/CD

The [CI/CD skill](cicd-agent/SKILL.md) diagnoses and fixes failing checks on an exact revision, changes pipeline configuration for a ticket, and assesses release or deployment readiness. It works with GitHub Actions, GitLab CI, Jenkins, CircleCI, and other hosts. It never weakens a check to get a passing result, and it leaves deployment, rollback, and secrets to the human unless you explicitly authorize an action and name its target environment.

Copy `cicd-agent/SKILL.md` into the target project at the path below. Keep `cicd` as the installed skill folder name.

| Assistant | Path in the target project | On-demand invocation |
| --- | --- | --- |
| Codex | `.agents/skills/cicd/SKILL.md` | `$cicd Diagnose the failing checks on PR #42.` |
| Claude Code | `.claude/skills/cicd/SKILL.md` | `/cicd Diagnose the failing checks on PR #42.` |
| Antigravity | `.agents/skills/cicd/SKILL.md` | `/cicd Diagnose the failing checks on PR #42.` |

For another assistant, attach or paste the full [skill file](cicd-agent/SKILL.md) as instructions and give it access to the checkout and the failing run or ticket. Authorize reruns, pushes, or deployments explicitly when you want them.

Example requests:

> Use the CI/CD skill to find out why the integration job fails on PR #42. Compare with the last green run on main, fix it if the cause is in the pipeline, and hand code defects back with the evidence.

> Use the CI/CD skill to add a Node 22 entry to the test matrix for issue #130 and pin all third-party actions to commit SHAs. Open a PR against main.

> Use the CI/CD skill to assess whether commit abc1234 is ready to deploy to staging. Report blockers only; do not deploy.

In the review loop, use the CI/CD skill when required checks fail or stay pending on the candidate SHA.

## Work a pull request with both agents

Run the reviewer and coding skill in separate sessions or agent contexts. Give the reviewer the ticket and PR or MR and authorize posting if you want a separate comment for each finding. Inline comments are preferred where the host supports diff anchors. Give the coding agent the same ticket and the original thread links, and authorize publishing fixes and replies when desired. Each finding gets its own response with the decision, evidence, and validation. Give the reviewer the revised head for an independent re-review.

Comment authorship follows the authenticated account used by each session. Separate GitHub or GitLab identities require separate authorized accounts.

## Review loop

Use [the review-loop skill](review-loop/SKILL.md) to coordinate a ticket from implementation through independent re-review. The graph shows the handoff after each phase. The same loop works with GitHub PRs, GitLab MRs, or a patch and a written review.

To install it in a target project, copy `review-loop/SKILL.md` to `.agents/skills/review-loop/SKILL.md` for Codex or Antigravity, or `.claude/skills/review-loop/SKILL.md` for Claude Code. Supply the coding skill and reviewer prompt from this repository, either as attached files or accessible paths. You can also attach all three files to an assistant that accepts Markdown instructions.

> Use the review loop for issue #123 in this checkout. Open a PR against main, post independent findings inline, address them individually, and add a re-review reply in each original thread.

## Cross-repo release

The [cross-repo-release skill](cross-repo-release/SKILL.md) carries a change in a shared Terraform module, Helm chart, or library through release and into each consumer. It classifies the version bump against the producer's public contract, refuses to bump consumers to an unreleased version, replaces git branch refs with released versions, and opens one PR per consumer. Audit mode lists stale and branch-pinned references without changing anything.

| Assistant | Path in the target project | On-demand invocation |
| --- | --- | --- |
| Codex | `.agents/skills/cross-repo-release/SKILL.md` | `$cross-repo-release Bump consumers to the new module release.` |
| Claude Code | `.claude/skills/cross-repo-release/SKILL.md` | `/cross-repo-release Bump consumers to the new module release.` |
| Antigravity | `.agents/skills/cross-repo-release/SKILL.md` | `/cross-repo-release Bump consumers to the new module release.` |

> Use the cross-repo-release skill in audit mode. List every reference to terraform-aws-vault-building-blocks in vault and secrets-management-platform, with its pin and the latest release.

> Use the cross-repo-release skill to bump app-charts stateless-http-service to the latest release in secrets-management-platform. Read the upgrade guide first and open the PR against main.

## Claude Code plugin

This folder is also a Claude Code plugin, `dev-workflow-agents`. It installs the coding, CI/CD, review-loop, and cross-repo-release skills plus a `code-reviewer` subagent generated from [REVIEW.md](code-review-agent/REVIEW.md). The subagent has no Edit or Write tools, so it cannot change code while reviewing.

Try it for one session:

```bash
claude --plugin-dir /path/to/ClaudeAgents
```

Install it for every session from the local marketplace:

```bash
claude plugin marketplace add /path/to/ClaudeAgents
claude plugin install dev-workflow-agents@dev-workflow-agents-local --scope user
```

Skills are namespaced when installed as a plugin, for example `/dev-workflow-agents:coding`. After editing `REVIEW.md` or a checklist, regenerate the subagent with `claude-code/scripts/build-agents.sh`. Validate with `claude plugin validate .`.

## Claude Code guardrails for infrastructure repos

[claude-code/](claude-code/) holds settings and hooks for repositories that manage live infrastructure (Terraform, Helm, Kubernetes, Vault, AWS).

| File | Purpose |
| --- | --- |
| `settings.template.json` | Permission deny rules for state-changing `terraform`, `helm`, `kubectl`, `vault`, and force-push commands, and for reading `*.tfvars` and state. Wires the two hooks below. |
| `hooks/guard-infra-commands.sh` | `PreToolUse` hook that blocks the same commands when deny rules miss them: flags before the subcommand (`terraform -chdir=x apply`), full binary paths, `sh -c`, and `$(…)`. Read-only forms such as `terraform plan`, `terraform state list`, and `helm template` pass. |
| `hooks/format-edited-file.sh` | `PostToolUse` hook that runs `gofmt` or `terraform fmt` on each edited file when the tool is installed. |
| `scripts/install-into-repo.sh` | Copies the hooks and settings into a repository's `.claude/` and runs the Cursor sync below. Keeps an existing `settings.json` unless given `--force`. |
| `scripts/sync-cursor-rules.sh` | Converts `.cursor/rules/*.mdc` (`globs:`) into `.claude/rules/*.cursor.md` (`paths:`) and symlinks `.cursor/skills/*` into `.claude/skills/`, so Cursor stays the source of truth. |
| `scripts/build-agents.sh` | Regenerates `agents/code-reviewer.md` from `code-review-agent/REVIEW.md`. |

```bash
claude-code/scripts/install-into-repo.sh /path/to/repo
```

Deny rules match command text and are not a security boundary on their own; the guard hook covers common evasions but is also pattern-based. Keep cloud credentials scoped so that a missed command still cannot change production.
