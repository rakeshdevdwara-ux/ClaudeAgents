# HashiCorp Vault review checklist

References: [Vault policies](https://developer.hashicorp.com/vault/docs/concepts/policies), [production hardening](https://developer.hashicorp.com/vault/docs/concepts/production-hardening), [tokens](https://developer.hashicorp.com/vault/docs/concepts/tokens), [leases](https://developer.hashicorp.com/vault/docs/concepts/lease), [AWS auth](https://developer.hashicorp.com/vault/docs/auth/aws), [Kubernetes auth](https://developer.hashicorp.com/vault/docs/auth/kubernetes), [JWT/OIDC auth](https://developer.hashicorp.com/vault/docs/auth/jwt), [identity tokens](https://developer.hashicorp.com/vault/docs/secrets/identity/identity-token), [database secrets engine](https://developer.hashicorp.com/vault/docs/secrets/databases), [audit devices](https://developer.hashicorp.com/vault/docs/audit), and [Integrated Storage (Raft)](https://developer.hashicorp.com/vault/docs/configuration/storage/raft). Apply this checklist to policy HCL, Terraform `vault_*` resources, Helm values for the Vault server, and application code that calls the Vault API.

## Before reading the diff

1. Identify the edition. **OSS deployments cannot use** namespaces, Sentinel (EGP/RGP), control groups, MFA enforcement on paths, performance or DR replication, or HSM auto-unseal; flag any such usage as a defect.
2. Identify the auth method and principal each policy is attached to. A policy's risk depends on who receives it.
3. For Terraform-managed Vault, read the plan: replacing an auth backend or secrets mount destroys its roles, leases, or data.

## Policies — Security and privacy

| Check | Flag when | Usual score |
|---|---|---|
| Root-equivalent | `path "*"` with any write capability, or `sudo` on `*` / `sys/*` | Must fix unless the ticket and a named owner justify it |
| `sys/` | Write access to `sys/policies/*`, `sys/auth/*`, `sys/mounts/*`, `sys/audit*`, `sys/raw/*`, `sys/seal`, `sys/rotate*`, `sys/leases/revoke-prefix*` | Must fix |
| Auth and identity writes | Write to `auth/*/role/*`, `auth/token/create*` (especially `create-orphan`, `create/<role>` with broad policies), `identity/entity*`, `identity/group*`, `identity/oidc/*` — these let a holder grant itself more access | Must fix unless it is an admin automation identity |
| Globs | `*` or `+` wider than the ticket needs; a glob that also matches other teams' paths; `+` segments that cross tenant boundaries | Should fix |
| KV v2 paths | Policy on `secret/foo` instead of `secret/data/foo` and `secret/metadata/foo`; `delete`/`destroy` paths granted to readers | Should fix (often a functional bug) |
| Capabilities | `list` on parents exposing other tenants' key names; `create`/`update` where `read` suffices; `deny` used where narrower grants would do | Should fix |
| Templating | Hard-coded per-entity paths where `{{identity.entity.aliases.<accessor>.name}}` or metadata templating fits; templating with the wrong mount accessor | Good to fix |
| Parameter constraints | Write policies on sensitive endpoints without `allowed_parameters` / `denied_parameters` where the endpoint accepts dangerous parameters | Should fix |

## Auth methods and roles

| Check | Flag when |
|---|---|
| AWS auth | Roles bound with wildcard `bound_iam_principal_arn`; `auth_type = ec2` where `iam` is expected; `resolve_aws_unique_ids = false` (allows a recreated principal with the same ARN to log in); cross-account STS role trust broader than the Vault IAM role. |
| Kubernetes auth | `bound_service_account_names` or `bound_service_account_namespaces` set to `*`; `disable_iss_validation` or missing `kubernetes_ca_cert`; audience not bound. |
| JWT/OIDC | No `bound_audiences`; `bound_claims` missing or using glob matching on `sub`; `bound_issuer` unset; `user_claim` that can be chosen by the caller; `verbose_oidc_logging` in production; `allowed_redirect_uris` with wildcards or `http://`. |
| Token roles | `orphan = true`, `renewable` with long `token_max_ttl`, `period` tokens for workloads that could re-authenticate. |
| TTLs | Missing `token_ttl` / `token_max_ttl` (inherit system default, often 32 days); TTLs longer than the workload's run time; `max_lease_ttl` raised on a mount. |
| Default policy | Roles that do not set `token_no_default_policy` where the `default` policy grants more than needed. |
| Root tokens | Root token generated, stored, or used outside a documented break-glass procedure; root token in CI, env vars, or code. |

## Secrets engines

| Check | Flag when |
|---|---|
| KV | KV v1 for new data; `max_versions` or `delete_version_after` changed without a retention decision; `cas_required` disabled where writers race. |
| Database | `creation_statements` granting `SUPERUSER`, `ALL PRIVILEGES`, or ownership; missing `revocation_statements`; static roles used where dynamic fit; `default_ttl` / `max_ttl` long or unset; root credential not rotated after configuration. |
| Leases | Code that requests credentials per request without reusing leases (lease explosion); no renewal or no revocation on shutdown. |
| Transit / PKI | Exportable keys or `allow_plaintext_backup`; PKI roles with `allow_any_name` or `allow_subdomains` too broad; long certificate TTLs. |

## Operations and hardening

| Check | Flag when |
|---|---|
| Audit | Audit device removed or disabled; only one audit device (Vault blocks requests if the only device fails); `log_raw = true`; `hmac_accessor = false` without a reason. |
| TLS | `tls_disable = true` outside local development; `VAULT_SKIP_VERIFY` or `tls_skip_verify` in clients. |
| Seal | Unseal keys or recovery keys stored outside the documented location; KMS key policy granting decrypt broadly; auto-unseal key without rotation or replica plan. |
| Raft and backups | Snapshot storage without encryption or retention; snapshot role able to restore; peers not using `retry_join` with TLS. |
| UI and listeners | UI or API exposed publicly without the intended ingress controls; `x_forwarded_for_authorized_addrs` too broad. |
| Memory and core dumps | `disable_mlock = true` without integrated storage justification; core dumps not disabled in the container. |

## Application code calling Vault

| Check | Flag when |
|---|---|
| Token handling | Tokens logged, included in errors, stored on disk, or passed in URLs; tokens not renewed before expiry; no re-authentication path. |
| Least privilege | The service's Vault role grants more than the code paths in the diff use. Report the gap even when it predates the change, as Future. |
| Response handling | `nil` secret or `nil` `Data` not handled (`Logical().Read` returns `nil, nil` for missing paths); KV v2 `data.data` nesting ignored. |
| Retries | Unbounded retries on 403/400; no backoff on 429/5xx; sealed or standby responses (503) not handled. |
| Namespaces | Client sets a namespace header in an OSS deployment. |
