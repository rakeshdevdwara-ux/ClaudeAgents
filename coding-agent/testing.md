# Writing tests

Companion to the [coding skill](SKILL.md). Use it during the red step to write each test. The repository's own test conventions (`AGENTS.md`, `CONVENTIONS.md`, existing tests in the package) take precedence; match the style of the nearest existing tests. The [review checklists](../code-review-agent/checklists/) check the same rules, so tests written this way pass review.

## Rules for every stack

- **Test behavior, not implementation.** Assert on outputs, returned errors, persisted state, emitted events, and rendered resources — not on private fields, call order, or log text unless the log is the contract.
- **One reason to fail.** Each test or table case checks one behavior. Name it for the behavior: `TestStore_Load_rejectsEmptyInput`, not `TestLoad2`.
- **Failure paths are tests too.** For every success case, ask what happens on invalid input, a downstream error, a timeout, an empty result, and a duplicate request. Write those cases.
- **Deterministic.** No real network, wall-clock sleeps, random seeds, or shared global state. Inject clocks, random sources, and clients. Use synchronization (channels, wait groups, polling with a deadline) instead of `sleep`.
- **Isolated.** Each test sets up and tears down its own state and runs in any order and in parallel with others where the framework allows it.
- **Readable failure messages.** A failing test says what was expected and what happened, with the input that caused it.
- **No secrets.** Use obviously fake values (`test-token`, `example.com`, `000000000000`). Never copy real credentials, ARNs, or hostnames from other environments into fixtures.
- **Never weaken a test to get green.** Do not delete, skip, loosen, or retry a failing test; fix the code or report the conflict.

## Go

References: [Uber Go Style Guide § Test Tables](https://github.com/uber-go/guide/blob/master/style.md#test-tables), [Go Code Review Comments § Useful Test Failures](https://go.dev/wiki/CodeReviewComments#useful-test-failures), [`testing` package](https://pkg.go.dev/testing).

| Rule | How |
| --- | --- |
| Table tests | Use a slice of cases with a `give`/`want` (or `input`/`want`) shape and `t.Run(tt.name, …)`. Keep one code path per table; if cases need `if tt.shouldX` branches, split them into separate tests (Uber § Avoid Unnecessary Complexity in Table Tests). |
| Parallel | Call `t.Parallel()` in tests and subtests that do not share state. On Go < 1.22 copy the loop variable (`tt := tt`); on Go ≥ 1.22 do not. |
| Assertions | Use the assertion library the package already uses (often `testify/require` for preconditions and `assert` for checks). Otherwise use `if got != want { t.Errorf("Func(%v) = %v, want %v", in, got, want) }`. Compare structs with `cmp.Diff` or `assert.Equal`, not field by field. |
| Errors | Assert error identity with `errors.Is` / `errors.As` (or `require.ErrorIs`), not by matching `err.Error()` text, unless the message is the contract. |
| Helpers | Mark helpers with `t.Helper()`. Register cleanup with `t.Cleanup`. Use `t.TempDir()` for files and `t.Setenv` for environment. |
| Dependencies | Define small interfaces at the consumer and pass fakes (structs with configurable fields or funcs). Use the mocking library only where the repository already does. |
| Concurrency | Run changed packages with `go test -race`. Test goroutine shutdown: start, cancel the context or call `Close`, and assert the goroutine exits (for example with `goleak` if the repo uses it). |
| Integration | Use the repository's integration approach (for example `testcontainers-go`) behind the build tag or naming the repo uses (`//go:build integration`). Never point integration tests at shared environments. |
| HTTP | Test handlers with `httptest.NewRecorder` / `httptest.NewServer`. Assert status, headers, and decoded body. Include unauthorized, forbidden, bad-request, and not-found cases. |
| Golden files | Use them only for large stable outputs; keep an `-update` flag and review golden diffs as code. |
| Red step | A compile error is not a valid red. Add the exported signature returning zero values, then let the assertion fail. |
| Run | `go test ./<pkg>/... -run 'TestName' -v` for red and green; `go test -race ./...` for the full check. |

## Terraform

References: [Terraform tests](https://developer.hashicorp.com/terraform/language/tests), [mocks](https://developer.hashicorp.com/terraform/language/tests/mocking). Requires Terraform ≥ 1.7 for mocks.

| Rule | How |
| --- | --- |
| Location | `tests/*.tftest.hcl` in the module (or the repository's existing location). One file per behavior area. |
| No credentials | Use `mock_provider "aws" {}` and `mock_provider "vault" {}` with `mock_resource` / `mock_data` defaults, or `override_resource` / `override_data` for specific values. Tests must run with no cloud or Vault access. |
| Plan by default | Use `command = plan` in `run` blocks unless the assertion needs apply-time values from mocks. Never run tests against real backends. |
| Assertions | `assert { condition = … error_message = "…" }` on resource arguments, counts, `for_each` keys, outputs, and rendered JSON or HCL (decode with `jsondecode` before comparing). |
| Validation | Test every `validation {}` block with `expect_failures = [var.name]` for a bad input and a passing run for a good one. |
| Feature flags | For each `enable_*` flag, one run with it off (asserting zero resources) and one with it on. |
| Addresses | When refactoring, assert the resource addresses that `moved {}` blocks target still exist. |
| IAM and policies | Decode rendered IAM and Vault policy documents and assert exact actions, resources, paths, and capabilities — including that nothing broader (`*`, `sudo`) appears. |
| Characterization | When changing logic covered by a characterization test (a test that pins the full rendered output), update it deliberately and explain each changed line in the PR. |
| Red step | Write the `run` block and assertion first; run `terraform test -filter=tests/<file>.tftest.hcl` and see the assertion fail. |

## Helm

References: [helm-unittest](https://github.com/helm-unittest/helm-unittest), [Helm chart tests](https://helm.sh/docs/topics/chart_tests/).

| Rule | How |
| --- | --- |
| Location | `<chart>/tests/*_test.yaml`, one suite per template file. |
| Cases per values | For each new or changed value, one case with the default and one with the value set. Include disabled-feature cases asserting `hasDocuments: count: 0`. |
| Assertions | Prefer targeted asserts (`equal`, `contains`, `isKind`, `matchRegex`, `notExists`) on specific paths over full snapshots. Use snapshots only for small, stable templates and review snapshot diffs as code. |
| Security context | Assert `runAsNonRoot`, `allowPrivilegeEscalation: false`, dropped capabilities, and `readOnlyRootFilesystem` for workload templates. |
| Fixtures | Render every environment or test fixture values file in CI (`helm template -f …`); add a fixture for new combinations. |
| Contract | For shared charts, add a case proving existing values still render the same output when a new key is added. |
| Red step | Write the suite, run `helm unittest <chart> -f 'tests/<file>_test.yaml'`, and see the assertion fail before editing the template. |

## Vault configuration and code

- Policies defined in Terraform: test the rendered policy with `terraform test` as above; assert both the granted paths and the absence of broader grants.
- Application code calling Vault: unit test against a fake that implements the repository's Vault client interface, covering missing secrets (`nil` secret), permission denied (403), sealed or unavailable (503), and token expiry. Integration test against a dev-mode Vault container when the repository already does.
- Never test against a shared or production Vault.

## Python, TypeScript, Java

| Stack | Defaults when the repository has no convention |
| --- | --- |
| Python | `pytest` with `@pytest.mark.parametrize` for tables, fixtures for setup, `tmp_path` and `monkeypatch` for isolation, `pytest.raises` with a `match` for errors. |
| TypeScript / Node | The repository's runner (`vitest`, `jest`, or `node:test`); `describe`/`it` per behavior; `it.each` for tables; fake timers instead of real waits; assert rejected promises with `await expect(…).rejects`. |
| Java | JUnit 5 with `@ParameterizedTest` for tables, AssertJ or the repository's assertion library, Testcontainers for integration where already used. |

## Coverage

- Report coverage for changed packages with the repository's tool (`go test -cover`, `pytest --cov`, …). New and changed lines should be covered; explain any uncovered branch.
- Coverage is evidence, not the goal: a covered line without an assertion on its effect is not tested.
