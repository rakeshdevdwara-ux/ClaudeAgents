# Helm and Kubernetes review checklist

References: [Helm chart best practices](https://helm.sh/docs/chart_best_practices/), [Kubernetes Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/) (target **restricted**), [Kubernetes security checklist](https://kubernetes.io/docs/concepts/security/security-checklist/), NSA/CISA Kubernetes Hardening Guide (v1.2), the [CIS Kubernetes Benchmark](https://www.cisecurity.org/benchmark/kubernetes), and Kubernetes [configuration best practices](https://kubernetes.io/docs/concepts/configuration/overview/). Tools that encode these: `helm lint`, [helm-unittest](https://github.com/helm-unittest/helm-unittest), [kubeconform](https://github.com/yannh/kubeconform), [kube-linter](https://github.com/stackrox/kube-linter), and [Trivy](https://trivy.dev/) or [Checkov](https://www.checkov.io/) for manifests. The repository's chart linter (for example ChartKop) and conventions take precedence.

## Before reading the diff

1. Identify whether the chart is a **shared chart** (published, consumed as a dependency) or an **application chart** (deployed with per-environment values). Contract rules apply to shared charts.
2. When execution is authorized: `helm dependency build`, `helm lint`, `helm template` with **every** environment or stage values file (and each test fixture), `helm unittest`, and the project's chart linter. Compare rendered output before and after the change. Never run `install`, `upgrade`, `uninstall`, or `rollback`.
3. Rendered-manifest diffs are the strongest evidence. Say when none was produced.

## Values contract — usually Must fix for shared charts

| Check | Flag when |
|---|---|
| Keys | A `values.yaml` key removed, renamed, or moved; a type changed (string ↔ map ↔ list). |
| Defaults | A default changed so every consumer's rendered output changes (resources, replicas, probes, security context, ports, annotations). |
| Release type | The commit type, PR title, or label implies a smaller version bump than the contract change; no upgrade-guide entry for a breaking change. |
| Schema | `values.schema.json` not updated for new or changed keys, when the chart has one. |
| Dependencies | Subchart version bumped without reading its upgrade notes; version ranges instead of pinned versions; `Chart.lock` not updated. |
| Documentation | New values not documented in `values.yaml` comments or README. |

## Template correctness

| Check | Flag when | Reference |
|---|---|---|
| Names and labels | Not using the chart's helpers for names and labels; selector labels changed on an existing Deployment or StatefulSet (immutable; the upgrade fails) | Best practices § Labels |
| Rendering | `required` missing on mandatory values; unquoted strings that YAML parses as numbers or booleans; `toYaml` without `nindent`; whitespace-chomping errors | Best practices § Templates |
| Conditionals | A feature flag that renders a partial object (for example a Service without its Deployment port) | — |
| Immutable fields | Changes to StatefulSet `volumeClaimTemplates`, `serviceName`, or Job `template` that force recreate | Kubernetes API |
| Hooks | Helm hooks without `hook-delete-policy`; hook weights that race | Best practices § Hooks |
| CRDs | CRDs in `templates/` instead of `crds/`, or CRD changes without an upgrade plan | Best practices § CRDs |
| API versions | Deprecated or removed Kubernetes API versions for the target cluster version | Kubernetes deprecation guide; kubeconform |

## Security — Pod Security Standards restricted, CIS, NSA/CISA

| Check | Flag when |
|---|---|
| Run as non-root | `runAsNonRoot: true` missing; `runAsUser: 0`. |
| Privilege | `privileged: true`; `allowPrivilegeEscalation` not `false`; capabilities not `drop: [ALL]`, or added beyond `NET_BIND_SERVICE` without a reason. |
| Filesystem | `readOnlyRootFilesystem` not `true` without a reason. |
| Host access | `hostNetwork`, `hostPID`, `hostIPC`, or `hostPath` volumes; `hostPort`. |
| Seccomp | `seccompProfile.type` not `RuntimeDefault` or `Localhost`. |
| Service accounts | `automountServiceAccountToken` not disabled for pods that do not call the API; workloads sharing the `default` service account; IRSA annotations granting a broader role than needed. |
| RBAC | `ClusterRole` where a `Role` suffices; wildcard verbs or resources; `secrets` `get`/`list`/`watch` cluster-wide; `escalate`, `bind`, `impersonate`. |
| Secrets | Secret values in `values.yaml`, ConfigMaps, annotations, or env literals; secrets as env vars where files are expected by policy; External Secrets referencing broad Vault paths. |
| Images | `latest` or mutable tags; no digest pin where the project requires it; `imagePullPolicy` inconsistent with tag pinning; images from unapproved registries. |
| Network | No NetworkPolicy where the platform expects default-deny; Services of type `LoadBalancer` or `NodePort` added; ingress without TLS. |

## Reliability

| Check | Flag when |
|---|---|
| Resources | Missing CPU and memory requests; memory limit missing; limits lower than observed usage. |
| Probes | Missing readiness probe; liveness probe identical to readiness or hitting dependencies; startup probe missing for slow starters. |
| Availability | Replicas below 2 for user-facing services without a PodDisruptionBudget; PDB that blocks all evictions; no anti-affinity or topology spread. |
| Rollout | `maxUnavailable` / `maxSurge` that can take all pods down; `terminationGracePeriodSeconds` shorter than drain time; no `preStop` for connection draining. |
| Autoscaling | HPA min/max inconsistent with replicas; scaling on a metric that is not exported. |
