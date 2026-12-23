# Go review checklist

Primary reference: the [Uber Go Style Guide](https://github.com/uber-go/guide/blob/master/style.md) (cited below as **Uber §**). It builds on [Effective Go](https://go.dev/doc/effective_go), [Go Code Review Comments](https://go.dev/wiki/CodeReviewComments), and [Go Common Mistakes](https://go.dev/wiki/CommonMistakes). The repository's own conventions, `go.mod` Go version, and linter config take precedence; cite the conflict when they differ.

Apply the checklist to changed and directly affected code only. Skip any item the project's linter already enforces in CI unless the linter is disabled for that code. Cite the Uber section in each finding, for example: "Uber § Handle Errors Once".

## Before reading the diff

1. Read `go.mod` for the Go version. Rules marked **(version)** depend on it.
2. Read `.golangci.yml` or the project's lint setup. The Uber baseline is `errcheck`, `goimports`, `revive`, `govet`, and `staticcheck` run through `golangci-lint` (Uber § Linting). Note any of these the project lacks.
3. When execution is authorized, prefer evidence over reading: `go build ./...`, `go vet ./...`, `go test -race ./...` for changed packages, `staticcheck` or `golangci-lint run`, and `govulncheck ./...` when dependencies changed.

## Correctness and safety — usually Must fix or Should fix

| Check | Flag when | Reference |
|---|---|---|
| Errors handled once | An error is both logged and returned, logged at several layers, or ignored (`_ =` or unchecked return) without a comment explaining why | Uber § Handle Errors Once; `errcheck` |
| Error wrapping | Context is lost (`return err` where the caller cannot tell what failed), `%v` used where callers match with `errors.Is`/`As`, or `%w` exposes an internal error the package should not commit to | Uber § Error Wrapping |
| Error matching | String comparison on `err.Error()`; `==` against a wrapped error instead of `errors.Is`; type switch instead of `errors.As` | Uber § Error Types |
| Error types | Callers need to match but the error is an inline `errors.New`/`fmt.Errorf`; or a custom type is added where a sentinel `var` suffices | Uber § Error Types |
| Error naming | Sentinel errors not named `Err…`/`err…`; custom error types not suffixed `Error`; wrap context starting with "failed to"; error strings capitalized or ending in punctuation | Uber § Error Naming, Error Wrapping; Go Code Review Comments § Error Strings |
| Type assertions | Single-value `x.(T)` on data that can have another type | Uber § Handle Type Assertion Failures |
| Panics | `panic` used for recoverable errors in library or request code; missing `recover` boundary only where the project expects one | Uber § Don't Panic |
| Exit | `os.Exit` or `log.Fatal` outside `main`; more than one exit point in `main`; deferred cleanup skipped by an exit | Uber § Exit in Main, Exit Once |
| Goroutine lifetime | Fire-and-forget goroutine with no stop signal or wait; goroutine started in `init()`; no way for callers to shut it down | Uber § Don't fire-and-forget goroutines, Wait for goroutines to exit, No goroutines in `init()` |
| Context | I/O function without `ctx context.Context` as first parameter; `context.Background()` inside request paths; context stored in a struct; cancel func not called | Go Code Review Comments § Contexts; `govet lostcancel` |
| Data races | Shared state mutated without a lock or atomic; map written from several goroutines; loop variable captured by a goroutine when `go.mod` < 1.22 **(version)** | Go race detector; Uber § Parallel Tests |
| Mutexes | Mutex copied by value (value receiver, struct copy); embedded `sync.Mutex` in an exported struct exposing `Lock`/`Unlock`; pointer to mutex where the zero value works | Uber § Zero-value Mutexes are Valid; `govet copylocks` |
| Atomics | Raw `int32`/`int64` mixed with plain reads; prefer typed atomics — `go.uber.org/atomic` per Uber, or `sync/atomic.Int64`/`Bool` on Go ≥ 1.19 **(version)** | Uber § Use go.uber.org/atomic |
| Slices and maps at boundaries | Caller-owned slice or map stored without copying; internal slice or map returned so callers can mutate state, especially under a mutex | Uber § Copy Slices and Maps at Boundaries |
| Defer cleanup | Resource (file, lock, response body, rows, span) not released on every path; `defer` inside a long loop; ignored `Close` error on a writer | Uber § Defer to Clean Up |
| Channels | Buffered channel size other than 0 or 1 without a justified bound; send on a channel that can block forever; close by the receiver | Uber § Channel Size is One or None |
| nil handling | Returning a nil pointer as a non-nil interface (typed nil); `len(s) == 0` vs `s == nil` confusion; JSON `null` vs `[]` contract change | Uber § nil is a valid slice; Go FAQ "nil error" |
| Interface compliance | Exported type meant to satisfy an interface without a compile-time check `var _ I = (*T)(nil)` | Uber § Verify Interface Compliance |
| Receivers | Mixed value and pointer receivers on one type; value receiver on a type with a mutex or large struct; pointer to an interface | Uber § Receivers and Interfaces, Pointers to Interfaces |
| Time | `int`/`int64` for durations or instants; `time.Duration` sent to external systems without unit in the field name; wall-clock math for elapsed time | Uber § Use `"time"` to handle time |
| Enums | `iota` enum where the zero value is a valid state by accident | Uber § Start Enums at One |
| Marshaled structs | Struct encoded to JSON/YAML/etc. without explicit field tags; renamed field or tag that changes the wire format | Uber § Use field tags in marshaled structs |
| Mutable globals | Package-level mutable state (including swappable function vars) instead of injected dependencies | Uber § Avoid Mutable Globals |
| `init()` | `init()` doing I/O, reading env or files, depending on ordering, or starting goroutines | Uber § Avoid `init()` |
| Embedding in public structs | Exported struct embeds a type and leaks its methods into the public API, freezing the implementation | Uber § Avoid Embedding Types in Public Structs, Embedding in Structs |
| Built-in names | Variables or fields shadowing `error`, `string`, `len`, `new`, `copy`, etc. | Uber § Avoid Using Built-In Names; `govet` shadow / `predeclared` |
| Security | SQL built with string concatenation; `exec.Command` with untrusted input via a shell; `math/rand` for tokens; `InsecureSkipVerify`; secrets in logs or error messages; unbounded `io.ReadAll` on request bodies; HTTP server without timeouts | `gosec`; OWASP checklist in [security.md](security.md) |

## Performance — usually Good to fix, Should fix on hot paths

| Check | Flag when | Reference |
|---|---|---|
| strconv | `fmt.Sprint`/`Sprintf` to convert primitives on a hot path | Uber § Prefer strconv over fmt |
| String to bytes | Repeated `[]byte("const")` in a loop | Uber § Avoid repeated string-to-byte conversions |
| Capacity | Slice or map built in a loop of known size without `make(…, 0, n)` / `make(map…, n)` | Uber § Prefer Specifying Container Capacity |
| Allocation in loops | Per-iteration allocation, regex compilation, or `defer` that could move out of the loop | Effective Go; profiling evidence when available |

Only report performance findings with a plausible hot path or measured evidence.

## Style and readability — usually Good to fix or Future

Report only on changed lines, and only when it affects readability or the project does not lint it.

| Check | Reference |
|---|---|
| Reduce nesting: early returns, no `else` after `return` | Uber § Reduce Nesting, Unnecessary Else |
| Reduce variable scope: `if err := …; err != nil` | Uber § Reduce Scope of Variables |
| Naked parameters: `f(true, false)` without `/* name */` comments or named types | Uber § Avoid Naked Parameters |
| Struct initialization: field names always; omit zero-value fields; `var x T` for zero structs; `&T{}` over `new(T)` | Uber § Initializing Structs |
| Maps: `make` for empty maps, literals for fixed contents | Uber § Initializing Maps |
| Declarations: group related `const`/`var`/`type`; `:=` for locals; top-level `var` without redundant type | Uber § Group Similar Declarations, Local Variable Declarations, Top-level Variable Declarations |
| Unexported globals prefixed `_` (except `err…` sentinels) | Uber § Prefix Unexported Globals with _ |
| Imports: stdlib group then others; alias only on conflict or when the package name differs from the path | Uber § Import Group Ordering, Import Aliasing |
| Package names: short, lowercase, no `util`/`common`/`shared`/plural | Uber § Package Names |
| Function names: MixedCaps; test names may use underscores | Uber § Function Names |
| Function order: exported first, by receiver, constructors after the type | Uber § Function Grouping and Ordering |
| Raw string literals instead of escaping | Uber § Use Raw String Literals to Avoid Escaping |
| Printf format strings as `const`; Printf-style function names end in `f` | Uber § Format Strings outside Printf, Naming Printf-style Functions |
| Line length: soft limit 99 characters | Uber § Avoid overly long lines |
| Consistency with surrounding code beats any single rule | Uber § Be Consistent |

## Patterns

| Check | Flag when | Reference |
|---|---|---|
| Table tests | Repeated near-identical test functions that should be a table; or a table with branching `if tt.shouldX` logic that should be split | Uber § Test Tables, Avoid Unnecessary Complexity in Table Tests |
| Parallel tests | `t.Parallel()` in a loop capturing the loop variable on Go < 1.22; on Go ≥ 1.22 the `tt := tt` copy is unnecessary **(version)** | Uber § Parallel Tests |
| Functional options | Constructor gaining a third or later optional parameter, or a config struct with many optional fields on a public API | Uber § Functional Options |
| Test quality | Assertions only on "no error"; missing failure-path tests; sleeps instead of synchronization; tests that hit real networks or shared services | Go Code Review Comments § Useful Test Failures |
| Fakes vs mocks, test containers | Follow the repository convention; flag deviations | Repository `CONVENTIONS.md` / `AGENTS.md` |

## Public API and compatibility

- Exported identifier removed, renamed, or its signature changed: Backward compatibility, Must fix unless the major version changes.
- Exported struct gains a required field, or a field changes type or tag.
- Error contract changes: a sentinel or type callers match is no longer returned or no longer wrapped with `%w`.
- `go.mod` Go version or a dependency's major version raised.
- New dependency: check license, maintenance, and `govulncheck`; prefer the standard library.
