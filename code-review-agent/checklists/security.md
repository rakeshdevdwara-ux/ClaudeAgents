# Cross-cutting standards checklist

Apply to every review regardless of language. Cite the standard and item in each finding (for example "CWE-89" or "OWASP API Security API1:2023"). Cite OWASP Top 10 categories by name, not by number such as A03, because the numbering changes between editions. These references define what "industry standard" means in a finding; the repository's own policies take precedence where stricter.

| Standard | Use it for |
|---|---|
| [OWASP Top 10](https://owasp.org/www-project-top-ten/) | Web application risk categories |
| [OWASP API Security Top 10](https://owasp.org/API-Security/) | HTTP and gRPC API risks (object-level authorization, mass assignment, resource limits) |
| [OWASP ASVS](https://owasp.org/www-project-application-security-verification-standard/) | Verifiable requirements for authentication, session, access control, validation, cryptography, logging |
| [CWE Top 25](https://cwe.mitre.org/top25/) | Naming the weakness class in a finding |
| [OWASP Cheat Sheet Series](https://cheatsheetseries.owasp.org/) | Concrete remediation guidance |
| [NIST SSDF (SP 800-218)](https://csrc.nist.gov/pubs/sp/800/218/final) | Secure development practices: dependency, build, and release hygiene |
| [SLSA](https://slsa.dev/) and [OpenSSF Scorecard](https://github.com/ossf/scorecard) | Supply chain: pinned dependencies, provenance, CI token permissions |
| [The Twelve-Factor App](https://12factor.net/) | Configuration in the environment, stateless processes, disposability, logs as streams |
| [Google SRE book](https://sre.google/sre-book/table-of-contents/) | Timeouts, retries with backoff, overload handling, graceful degradation |

## Security — Security and privacy

| Check | Flag when | Reference |
|---|---|---|
| Injection | Untrusted input reaches SQL, shell, LDAP, template, path, or log sinks without parameterization or encoding | OWASP Top 10 Injection; CWE-89, CWE-78, CWE-22, CWE-117 |
| Access control | A new endpoint or operation lacks an authorization check; object IDs from the request are used without verifying ownership; auth middleware bypassed for a route | OWASP Top 10 Broken Access Control; API1:2023, API5:2023; CWE-862, CWE-639 |
| Authentication | Tokens or credentials compared with non-constant-time comparison; JWTs accepted without verifying signature, `alg`, `iss`, `aud`, and expiry | ASVS authentication and session chapters; CWE-287, CWE-347 |
| Secrets | Credentials, tokens, or keys in code, config, logs, errors, tests, or PR text; secrets read from env and then logged at startup | CWE-798, CWE-532; Twelve-Factor III |
| Cryptography | Home-made crypto; MD5/SHA-1 for security; ECB mode; static IVs; non-crypto RNG for tokens; disabled TLS verification | OWASP Top 10 Cryptographic Failures; CWE-327, CWE-330, CWE-295 |
| Input validation | Unbounded request bodies, arrays, or pagination; missing size limits on uploads; mass assignment of request fields onto stored objects | API4:2023, API3:2023; CWE-400, CWE-915 |
| SSRF | Server fetches a URL or host derived from input without an allowlist | OWASP SSRF Prevention Cheat Sheet; CWE-918 |
| Deserialization | Decoding untrusted data into types with side effects; YAML with arbitrary type tags | OWASP Top 10 Software and Data Integrity Failures; CWE-502 |
| Error disclosure | Stack traces, internal hostnames, SQL, or upstream error bodies returned to clients | ASVS error handling requirements; CWE-209 |
| Logging and audit | Security-relevant actions (auth, permission changes, secret reads, deletes) not logged; sensitive data in logs | OWASP Top 10 logging and monitoring category; ASVS logging chapter |
| Rate limiting | Authentication, token issuance, or expensive endpoints without rate limits | API4:2023; CWE-307 |

## Supply chain and build

| Check | Flag when | Reference |
|---|---|---|
| New dependency | Unmaintained, unpinned, license-incompatible, or duplicating the standard library; known vulnerabilities (`govulncheck`, `trivy`, `npm audit`) | SSDF PW.4; Scorecard |
| Pinning | Container base images, CI actions, orbs, Terraform providers, or Helm dependencies on mutable tags or ranges | SLSA; Scorecard Pinned-Dependencies |
| CI permissions | Broader tokens or contexts for jobs that do not need them; secrets available to jobs that run untrusted PR code | Scorecard Token-Permissions |
| Generated or vendored code | Large generated or vendored diffs without the generator version or command | SSDF PS.3 |

## Reliability and operability

| Check | Flag when | Reference |
|---|---|---|
| Timeouts | Outbound calls without timeouts or deadlines; servers without read, write, and idle timeouts | SRE § Addressing Cascading Failures |
| Retries | Retries without backoff and jitter, without a cap, or on non-idempotent operations | SRE § Handling Overload |
| Idempotency | Create or mutate operations that double-apply on retry; jobs that are unsafe to rerun | — |
| Graceful shutdown | No handling of SIGTERM; in-flight work dropped; resources not flushed | Twelve-Factor IX |
| Configuration | Environment-specific values hard-coded; config that cannot change without a rebuild | Twelve-Factor III |
| Observability | New failure paths without logs, metrics, or trace spans; high-cardinality labels; missing correlation IDs | Project observability conventions |
| Migrations | Schema or data migrations that are not backward compatible with the running version during rollout; no rollback path | — |
