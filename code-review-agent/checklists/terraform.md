# Terraform review checklist

References: [HashiCorp Terraform style guide](https://developer.hashicorp.com/terraform/language/style), [standard module structure](https://developer.hashicorp.com/terraform/language/modules/develop/structure), [module composition](https://developer.hashicorp.com/terraform/language/modules/develop/composition), [refactoring with `moved`](https://developer.hashicorp.com/terraform/language/modules/develop/refactoring), [Terraform tests](https://developer.hashicorp.com/terraform/language/tests), [AWS IAM best practices](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html), [AWS Well-Architected Security Pillar](https://docs.aws.amazon.com/wellarchitected/latest/security-pillar/welcome.html), and the [CIS AWS Foundations Benchmark](https://www.cisecurity.org/benchmark/amazon_web_services). Static scanners that encode these: [tflint](https://github.com/terraform-linters/tflint) with the AWS ruleset, [Trivy](https://trivy.dev/) (successor to tfsec), and [Checkov](https://www.checkov.io/). The repository's own `.tflint.hcl`, module conventions, and workflow (TFC or Atlantis) take precedence.

## Before reading the diff

1. Identify whether the change is a **published module** (consumers pin versions) or a **root configuration** (applied to an environment). Contract rules apply to modules; blast-radius rules apply to roots.
2. Identify how the root is applied: Terraform Cloud workspace or Atlantis project. Find the speculative plan on the PR. **A plan is the strongest evidence for a Terraform review; say explicitly when none was available.**
3. When execution is authorized: `terraform fmt -check -recursive`, `terraform init -backend=false && terraform validate`, `tflint`, and `terraform test` in each changed module. Never run `apply`, `import`, or `state` commands.

## Plan and blast radius — usually Must fix until explained

| Check | Flag when |
|---|---|
| Destroy or replace | The plan destroys or replaces a resource, especially stateful ones (KMS keys, S3 buckets, databases, IAM roles in use, Vault mounts, auth backends). Replacing a Vault auth backend or secrets mount deletes its roles, leases, or data. |
| Address changes | A resource or module is renamed, moved between modules, or switched between `count` and `for_each` without a `moved {}` block. |
| `for_each` keys | Keys derived from values that change (list index, computed attributes, unordered sets of objects) so a reorder recreates resources. |
| Lifecycle | `prevent_destroy` removed from a stateful resource; `ignore_changes` added broadly (`all`) to hide drift; `create_before_destroy` missing where names must be unique. |
| Environment scope | A change meant for staging also changes production (shared locals, module defaults), or production is changed in the same PR as staging without a reason. |
| Drift | The plan shows changes not in the diff; the review must not attribute them to the change, and the drift needs an owner. |

## Module contract — usually Must fix for published modules

| Check | Flag when |
|---|---|
| Variables | Removed or renamed; `type` narrowed; default changed so existing callers change behavior; new variable without a default (breaks callers). |
| Outputs | Removed, renamed, or changed type; secret values without `sensitive = true`. |
| Feature flags | New subsystem not behind a default-off `enable_*` flag in a module whose pattern uses them. |
| Versions | `required_version` or provider floor raised; provider upper bound added that blocks consumers. |
| Release type | The PR's release label or commit type implies a smaller semantic-version bump than the contract change requires. |
| Documentation | Variables and outputs missing `description`; README or examples not updated for a new input. |

## Correctness and style

| Check | Flag when | Reference |
|---|---|---|
| Types and validation | `type = any` or missing `type`; constrained inputs without a `validation {}` block | Style guide § Variables |
| Naming | Resource names repeating the resource type, using hyphens, or not snake_case | Style guide § Naming |
| Layout | Not following `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`; providers configured inside a reusable module | Standard module structure |
| Module sources | Git sources with branch refs or no ref; registry sources without `version`; local paths escaping the repo | Module sources; Dependabot needs registry sources |
| Provider pins | Providers without a version constraint; lockfile policy not followed | Style guide § Versioning |
| Data sources | Data source lookups that fail on a fresh account or region; hard-coded account IDs, ARNs, or regions that should come from data sources or variables | Style guide |
| `count` vs `for_each` | `count` used for a collection of distinct objects | Style guide § `count` and `for_each` |
| Dynamic blocks | `dynamic` used where a static block is clearer | Style guide |
| Locals | Large computed locals with no test coverage; logic that belongs in a variable `validation` | — |
| Tests | New behavior without a `terraform test` case; tests that need real credentials instead of `mock_provider` / `override_resource` | Terraform tests |

## Security — Security and privacy; usually Should fix or Must fix

| Check | Flag when | Reference |
|---|---|---|
| IAM wildcards | `"Action": "*"`, `service:*`, or `"Resource": "*"` on write actions without a documented reason | AWS IAM best practices; CIS AWS |
| IAM trust | Trust policies with `"Principal": {"AWS": "*"}`, a whole account root without conditions, or OIDC trust without `sub`/`aud` conditions (IRSA trust without the service account `sub`) | AWS IAM best practices |
| Privilege escalation | Grants of `iam:PassRole` on `*`, `iam:CreatePolicyVersion`, `iam:AttachRolePolicy`, `sts:AssumeRole` on `*` | Well-Architected SEC03 |
| Encryption | S3, EBS, RDS, SQS, SNS, ElastiCache, or logs without encryption at rest; KMS keys without rotation; key policies granting `kms:*` to broad principals | CIS AWS; Well-Architected SEC08 |
| Public exposure | Security groups with `0.0.0.0/0` or `::/0` ingress beyond 443 on public load balancers; public S3 ACLs or missing public access block; public RDS | CIS AWS |
| Secrets | Secrets in variables with defaults, locals, `.tf` files, outputs, or `user_data`; secrets not marked `sensitive`; values read from SSM or Secrets Manager then written to outputs | Terraform sensitive values |
| Logging | CloudTrail, VPC flow logs, S3 access logs, or Vault audit devices disabled or removed | CIS AWS |
| Tagging | Required organization tags missing where the project enforces them | Project convention |

## Report notes

- Quote the plan lines for every destroy, replace, IAM change, and Vault policy change you cite.
- If the plan was unavailable, lower confidence on blast-radius findings and list the plan as missing evidence.
