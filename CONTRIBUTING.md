# Contributing Guide

This document defines the code standards, development workflow, and architectural conventions for the Realtime Messaging Platform. Every convention here is traceable to an Architecture Decision Record (ADR) — if a rule seems arbitrary, the linked ADR explains why it exists.

For project overview, architecture summary, getting started instructions, repository structure, and Makefile reference, see [README.md](README.md).

## Table of Contents

- [Our Standards](#our-standards)
- [Quick Start for Contributors](#quick-start-for-contributors)
- [Development Workflow](#development-workflow)
- [Clean Architecture](#clean-architecture)
- [Go Standards](#go-standards) *(detailed guide: [docs/standards/GO.md](docs/standards/GO.md))*
- [Terraform Standards](#terraform-standards) *(detailed guide: [docs/standards/TERRAFORM.md](docs/standards/TERRAFORM.md))*
- [Pull Request Process](#pull-request-process)
- [CI/CD Pipeline](#cicd-pipeline)
- [ADR Process](#adr-process)
- [Further Reading](#further-reading)

## Our Standards

This project values **clarity over cleverness**, **explicit over implicit**, and **minimal complexity for the current task**.

Before contributing, familiarize yourself with:

- The Architecture Decision Records in `docs/adr/`
- **[docs/standards/GO.md](docs/standards/GO.md)** — Go philosophy, invariants, code conventions, and testing
- **[docs/standards/TERRAFORM.md](docs/standards/TERRAFORM.md)** — Terraform invariants, file structure, naming, and security

## Quick Start for Contributors

**What will CI block?** Lint failures (`golangci-lint`), layer-rule violations (arch-go, CI's Architecture job), SDK isolation violations (`depguard`), failing unit tests, proto breaking changes (`buf breaking`), a committed OpenAPI spec that differs from what `proto/` generates (`make openapi-check`), non-compiling code, Terraform formatting/lint/validate/security failures. Run `make ci-local` before pushing — if it passes locally, CI will pass. See [CI/CD Pipeline](#cicd-pipeline).

**Where do I put Go code?** Each service has three layers: `port/` (entry points), `app/` (orchestration), `adapter/` (I/O). Business types go in `internal/domain/`. Dependencies flow inward only — `domain` imports nothing, `app` imports `domain`, ports and adapters import `app`. See [Clean Architecture](#clean-architecture).

**Where do I put Terraform?** Reusable modules in `terraform/modules/`, environment-specific configuration in `terraform/environments/{dev,prod}`. Providers are configured only in environments, never in modules. See [Terraform Standards](#terraform-standards).

**What must every Go function that does I/O accept?** `context.Context` as its first parameter. No exceptions. Partly CI-enforced, by the `Go Lint` job: `revive`'s `context-as-argument` rule checks that a context, when present, comes first; `contextcheck` and `noctx` catch a broken context chain and an HTTP request without one. That every I/O function takes a context at all is up to review. See [Go Conventions](docs/standards/GO.md#go-conventions).

**Where do ADRs live?** In `docs/adr/ADR-NNN.md`. There are currently 17. Read them before proposing changes to architecture, data flow, or consistency guarantees. See [ADR Process](#adr-process).

**What if I need to break a rule?** If a contribution would violate an existing convention but improves correctness or observability, don't work around it — [propose an ADR first](#when-to-write-an-adr). Rules are changed explicitly, never silently.

## Development Workflow

### Docker-Only Toolchain

Every Makefile target delegates to a Docker container. The `toolbox` service (`docker/toolbox.Dockerfile`) contains Go 1.26, `golangci-lint`, `buf` and its protoc plugins, `arch-go`, `gcloud`, `kubectl` and Terraform. Every Go tool and `kubectl` takes its version from [`versions.env`](versions.env), one line per tool; Terraform has its own `TERRAFORM_VERSION` (see [Tool versions](#tool-versions)). Delve and Air are in the service images (`docker/dev.Dockerfile`), from the same file. The layer check doesn't use the toolbox's arch-go: `scripts/arch-check.sh` installs `ARCH_GO_VERSION` from `versions.env` on every run in a `golang:1.26-bookworm` container.

```
make lint            # golangci-lint inside Docker
make test            # go test -race inside Docker
make proto           # buf generate inside Docker (Go stubs and the OpenAPI spec)
make build           # go build inside Docker
```

To run an ad-hoc command inside the toolbox:

```bash
docker compose run --rm toolbox go doc ./internal/domain
```

### The OpenAPI spec

`api/v1/openapi.swagger.json` is generated from `proto/` and committed. After a change to a proto file, a proto comment, or the buf or `protoc-gen-openapiv2` pin in `versions.env`, run `make openapi` and commit the spec. It regenerates at the pinned versions in its own container and, unlike `make proto`, doesn't run `buf dep update`. CI's `proto` job runs `make openapi-check`, which fails with the diff when the committed spec differs from what `proto/` generates.

### Upgrading Go Modules

Module upgrades run in the toolbox too. Generate the protobuf code first: `gen/` is not committed, and without it `go mod tidy` fails looking for `gen/` as a remote module. Use `buf generate` alone here, not `make proto`, which also runs `buf dep update` and can change `proto/buf.lock`. `make deploy` needs `gen/` too, for its image builds, and generates it itself as its first step (`scripts/proto-gen.sh`: `buf generate --clean` alone in the toolbox, before any cloud step, so no stub from a removed proto survives; it stops the deploy if the stubs can't be produced or a tracked file's status or content would change, including a file you have already modified).

```bash
docker compose run --rm toolbox sh -c 'cd proto && buf generate && cd .. && go get <module>@<version> && go mod tidy'
```

Commit `go.mod` and `go.sum` only. Upgrade a module family together (for example every `go.opentelemetry.io/otel` module to the same version), and run `make test` before opening the PR.

### Terraform Tooling

Terraform validation also runs inside Docker containers. The Makefile targets mirror the Go toolchain pattern:

```
make terraform-fmt       # check formatting
make terraform-fmt-fix   # fix formatting
make terraform-validate  # validate per environment
make terraform-lint      # tflint (naming, docs, google rules)
make terraform-security  # trivy security scan
```

All Docker-based, per PR0-INV-1 — same pattern as Go tooling. See [Terraform Standards](#terraform-standards) for the full conventions.

### Hot Reload (Air)

`make dev` starts each service with Air file watching. Per-service configs live in `.air/`:

```
.air/
├── gateway.toml
├── ingest.toml
├── fanout.toml
└── chatmgmt.toml
```

Air watches `.go` files, excludes `_test.go` and `gen/`, and rebuilds the relevant `cmd/` binary on change. Named Docker volumes (`go-mod-cache`, `go-build-cache`) persist between restarts for sub-second incremental builds.

### Debugging

Delve is available inside the dev containers on port 2345. Connect your IDE debugger to `localhost:2345` (adjust per service if running multiple simultaneously).

## Clean Architecture

Each service follows the Three Dots Labs interpretation of Clean Architecture with four layers: `port`, `app`, `adapter`, and a shared `domain`. This maps directly to the three-plane separation (ADR-002) and makes architectural boundaries visible in the directory tree — important for a project "intended to be read, reviewed, and reasoned about" (MVP Definition).

### Layer Definitions

**`domain/`** — Pure business logic and types. No external dependencies. Value objects, entities with behavior, domain error types, and business rule constants live here. This is the innermost ring. See [Domain Modeling](#domain-modeling-ddd-lite) below for how domain types are structured.

**`app/`** — Use cases and orchestration. Depends on `domain/` and on interfaces it defines. Coordinates calls to adapters via injected interfaces. Contains no I/O — all external calls go through interfaces.

**`port/`** — Entry points into the service. HTTP handlers, gRPC servers, WebSocket handlers, Kafka consumer entrypoints. Translates external protocols into `app/` calls. Performs request validation, serialization/deserialization, and error mapping to protocol-specific responses.

**`adapter/`** — Implementations of interfaces defined in `app/` or `domain/`. Firestore and Cloud SQL stores, Kafka producers, Memorystore operations, Secret Manager reads, gRPC clients to other services. This is where I/O lives.

### Boundary vs Core Model

The handbook's boundary/core framing is the conceptual model that our layer definitions implement. Internalize this separation — it drives every architectural decision.

```
┌─────────────────────────────────────────────────────────────────┐
│                     BOUNDARY LAYER                              │
│  HTTP handlers, gRPC servers, CLI commands, DB adapters         │
│  • Creates context with timeouts                                │
│  • Translates errors (domain → HTTP status)                     │
│  • Handles serialization/deserialization                        │
│  • Implements interfaces defined in core                        │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                       CORE LAYER                                │
│  Domain logic, business rules, pure functions                   │
│  • Receives context, respects cancellation                      │
│  • Returns domain errors                                        │
│  • Defines interfaces for dependencies                          │
│  • No knowledge of HTTP, SQL, wire formats                      │
└─────────────────────────────────────────────────────────────────┘
```

**Mapping to this project:** boundary = `port/` + `adapter/`, core = `app/` + `domain/`.

**Dependency rule:** Boundary imports core. Core never imports boundary.

> 📖 See handbook: [Package and Project Design](https://github.com/ae-lexs/go-senior-level-handbook/blob/main/08_PACKAGE_AND_PROJECT_DESIGN.md)

### Dependency Rule

Dependencies flow inward only:

```
port → app → domain
adapter → app → domain
adapter → domain
```

The following imports are **prohibited**. The layer rules are arch-go's, configured in `arch-go.yml` and run by `make lint-arch` (`scripts/arch-check.sh`, also in `make ci-local` and `make ci-fast`) and CI's Architecture job, which refuses a rule whose `package` pattern matches no package (#112); arch-go reads non-test files only. The SDK rules are `depguard`'s, configured in `.golangci.yml` and run by `make lint` and CI's Go Lint:

- 🚫 `domain` must not import `app`, `port`, or `adapter` — **CI-enforced** (arch-go, through `make lint-arch` in the `Architecture` job)
- 🚫 `app` must not import `port` or `adapter` — **CI-enforced** (arch-go, through `make lint-arch` in the `Architecture` job)
- 🚫 `port` must not import `adapter` directly (always goes through `app`) — **CI-enforced** (arch-go, through `make lint-arch` in the `Architecture` job)
- 🚫 A service (`gateway`, `ingest`, `fanout`, `chatmgmt`) must not import another service's packages — **CI-enforced** (arch-go, through `make lint-arch` in the `Architecture` job)
- 🚫 `internal/events`, the Kafka event wire contract (ADR-022 D1), must not import any `internal/` package — **CI-enforced** (arch-go, through `make lint-arch` in the `Architecture` job)
- 🚫 **The substrate is GCP, and the code says so** — **CI-enforced** (ADR-021; `scripts/check-no-aws.sh`, run by the `no-aws` CI job and `make check-no-aws`). The gate covers Go, Terraform, shell, protobuf and manifests, and rejects prior-substrate SDK imports, CLI calls and resource ARNs **as well as prior-substrate service names in comments**. Prose counts because a comment that explains a GCP construct by what it used to be on another cloud makes the file read as though it targets that cloud — which is exactly what happened to `internal/auth/remote_keys.go` before this gate existed.
  - **The rule:** explain what a thing **is**, and cite the ADR for what it replaced. "Secret Manager IDs are flat names, so structure is encoded with hyphens" beats "the old path segments become name components" — it is shorter, it is true on its own terms, and a reader who wants the history follows the ADR reference.
  - **`docs/` and Markdown are exempt, deliberately.** The ADRs *are* the migration's record — ADR-007's superseded data model, ADR-015 Appendix F's secret mapping, the retired TF-0/TF-1 decisions — and scrubbing them would destroy the reasoning this project exists to keep. README's "migrated from AWS to GCP" is the headline, not a leak.
- 🚫 Only `internal/kafka/` may import the franz-go client (`github.com/twmb/franz-go/pkg/kgo`) — **CI-enforced** (depguard rule `franz-go-kgo`, the `Go Lint` job)
- 🚫 Only `internal/events/` may import the franz-go schema registry client (`github.com/twmb/franz-go/pkg/sr`) — **CI-enforced** (depguard rule `franz-go-sr`, the `Go Lint` job)
- 🚫 Only `internal/redis/` may import `go-redis` — **CI-enforced** (depguard rule `go-redis`, the `Go Lint` job)

### Interface Placement

Interfaces are defined **near the consumer**, following idiomatic Go convention:

- `app/` defines interfaces for the adapters it calls (e.g., `MessageRepository`, `EventPublisher`)
- `adapter/` implements those interfaces
- `port/` calls `app/` directly via concrete application service types

Constructor injection in `main.go` wires adapters to application services. No dependency injection frameworks.

### Shared Packages

`internal/domain/`, `internal/firestore/`, `internal/redis/`, `internal/auth/`, `internal/secrets/`, and `internal/observability/` are shared across services. These are infrastructure adapters and cross-cutting concerns that multiple services depend on. They live outside individual service directories to avoid duplication but remain in `internal/` to prevent external import. (The former `internal/dynamo/` was removed in the AWS→GCP migration. Its first successor, **`internal/firestore/`**, landed with M1.1 and holds the identity-tier client, documents and stores; the Cloud SQL successor arrives with Module 2.) The same SDK-isolation rule `internal/dynamo` had applies to every cloud SDK: **only `internal/firestore/` may import `cloud.google.com/go/firestore`**, and **only `internal/secrets/` may import `cloud.google.com/go/secretmanager`** — enforced by the depguard rules `firestore` and `secretmanager` in `.golangci.yml` (run by `make lint` locally and by CI's `Go Lint` job), rather than by review. Each new GCP SDK gets the same treatment when its package lands: a depguard rule in the same block.

### Domain Modeling (DDD Lite)

The project follows a pragmatic subset of Domain-Driven Design — what Three Dots Labs calls "DDD Lite" — adapted for a distributed systems context. We adopt the tactical patterns that earn their keep in this codebase without the full strategic DDD apparatus. The guiding principle: **types with behavior, not data bags**.

#### Value Objects

All domain identifiers are value objects — types with validation constructors that guarantee "always valid in memory." Never pass raw `string` or `uint64` where a domain concept exists:

```go
// domain/chat_id.go

type ChatID struct {
    value string
}

func NewChatID(raw string) (ChatID, error) {
    if raw == "" {
        return ChatID{}, ErrEmptyChatID
    }
    if _, err := uuid.Parse(raw); err != nil {
        return ChatID{}, fmt.Errorf("invalid chat ID %q: %w", raw, ErrInvalidChatID)
    }
    return ChatID{value: raw}, nil
}

func (id ChatID) String() string { return id.value }
func (id ChatID) IsZero() bool  { return id.value == "" }
```

Key types that **must** be modeled as value objects: `ChatID`, `UserID`, `DeviceID`, `MessageID`, `Sequence`, `ClientMessageID`, `SessionID`. Each carries its own validation — callers cannot construct an invalid instance without explicitly ignoring an error. 🔍

#### Entities with Behavior

Domain entities expose behavior-oriented methods, not setters. Model the language of the domain:

```go
// Good — reflects how the business describes the action
msg, err := chat.SendMessage(userID, content, clientMsgID)
err := membership.Leave(userID)

// Bad — exposes internal state mutation
chat.SetLastSequence(seq + 1)
membership.SetStatus("left")
```

Private fields with public methods enforce invariants at the type level. If a struct can be put into an invalid state by setting a field, that field must be unexported. 🔍

#### Domain Errors

Error types carry failure semantics from ADR-009 (Tier 1/2/3 failures). Domain errors are not raw strings — they are queryable types:

```go
// domain/errors.go

var (
    ErrChatNotFound     = errors.New("chat not found")
    ErrNotMember        = errors.New("user is not a member of this chat")
    ErrDuplicateMessage = errors.New("duplicate client_message_id")
)

func IsRetryable(err error) bool { /* ADR-009 Tier classification */ }
func IsPermissionDenied(err error) bool { /* membership/auth errors */ }
```

#### What We Intentionally Skip

The following DDD patterns are **not adopted** for MVP — the project's complexity lives in distributed systems coordination (sequence allocation, exactly-once delivery, three-plane failure isolation), not in business rule complexity:

- **Full aggregate roots** with transactional consistency boundaries — our transactional boundaries are Postgres transactions (ADR-023), Firestore transactions (ADR-015 §5), and Kafka consumer offsets (ADR-011), not domain aggregates
- **Domain events** as first-class types emitted by entities — our events are Kafka messages the outbox relay publishes after the Postgres write commits (ADR-022, ADR-003)
- **CQRS command/query separation** — our read/write split is architectural (REST reads, WebSocket writes per ADR-005/ADR-006), making a separate command/query layer redundant
- **Domain services** — our "processes" are distributed system choreography (persist → produce → consume → fanout), orchestrated by the `app/` layer

These patterns may become valuable post-MVP if business rules grow in complexity (e.g., role-based permissions, message editing with time windows, reaction aggregation). The signal to revisit: when `app/` layer tests start testing business logic instead of orchestration.

## Go Standards

This project follows the [Go Senior-Level Handbook](https://github.com/ae-lexs/go-senior-level-handbook) as our authoritative Go style guide. `golangci-lint` (strict config) enforces the parts a linter can check; review covers the rest.

For the complete Go standards — invariants, decision matrices, common mistakes, code conventions, golangci-lint configuration, proto/API conventions, and testing philosophy — see **[docs/standards/GO.md](docs/standards/GO.md)**.

**Key invariants** (see full list in the standards doc):

| Category | Rule |
|----------|------|
| Interfaces | Accept interfaces, return structs; define at consumer |
| Errors | Handle or return — never both; wrap with context |
| Context | First parameter, named `ctx`; never store in structs |
| Concurrency | Every goroutine has an owner; use `errgroup` |
| Testing | Fakes over mocks; behavioral contracts over call order |

Enforcement: `golangci-lint` (v2, strict config), arch-go (`make lint-arch`), `depguard` — all CI-blocking.

## Pull Request Process

### Self-Review Checklist

Before opening a PR, verify your changes locally and run through this checklist. The commands map to our Docker-based toolchain:

```bash
# Go
make lint            # go fmt + go vet + golangci-lint (all linters)
make test            # go test -race ./...
make ci-local        # full CI pipeline locally

# Terraform
make terraform-fmt       # Terraform formatting
make terraform-lint      # tflint (naming, docs, google rules)
make terraform-validate  # terraform validate per environment
make terraform-security  # trivy HIGH/CRITICAL scan
```

Then confirm each item:

**Go:**

- [ ] No fire-and-forget goroutines
- [ ] Context passed explicitly, not stored in structs
- [ ] Errors handled OR returned, never both
- [ ] Interfaces defined at consumers, not producers
- [ ] Dependencies point inward (boundary → core)
- [ ] Tests use fakes, not mocks (where applicable)
- [ ] No `time.Sleep` in tests
- [ ] Internal slices/maps not exposed directly

**Terraform:**

- [ ] Every variable and output has `description` and `type`
- [ ] No credentials in code or `.tfvars`
- [ ] Providers configured only in `environments/`, never in `modules/`
- [ ] `.terraform.lock.hcl` committed; `.tfstate` never committed

### Before Opening

Run `make ci-local` to verify your changes pass all checks locally. This runs the same pipeline as CI:

```bash
make ci-local        # lint + test + build — if it passes, CI will pass
```

### Branch Names

A branch is named `<type>/<issue>-<slug>`, for example `ci/83-branch-name-check`:

- `<type>` is a commit type from the [Types](#types) table: the type of the change the branch carries.
- `<issue>` is the number of the issue the branch works on, without a leading zero.
- `<slug>` is lower-case letters and digits, in words joined by single hyphens, at most 40 characters. It is usually the issue title, shortened.

There are no exemptions: every PR's branch follows the rule. If a dependency bot is ever added, its branch pattern is revisited then (#83, D1). The squash merge keeps branch names off `main`, but the name ties a PR to its issue and its kind of change while it is open.

**The `branch-name-check` CI job enforces it** on every PR. The rules are in [`scripts/branch_name_check.py`](scripts/branch_name_check.py) (decided on #83): the full shape is checked, the types are read from this file, and no network call is made, so it doesn't check that the issue exists (D3). Run it locally with `make branch-name-check` for the current branch, or `BRANCH=<name> make branch-name-check` for another. Rename a branch with `git branch -m <type>/<issue>-<slug>`.

**An exception to "every check is one make target, run by the local hook, gate-check and CI alike":** the pre-commit hook and the factory's gate-check don't run this check. CI and `make branch-name-check` do (#83, D2). A branch is named once, when it is created, and its PR is where the name counts. Agent branches get their names from the factory's standards adapter.

### Assignees

Every PR has at least one assignee: the person who owns it until it merges. Who it is doesn't matter to the check; that it is someone does, so the PR shows up in that person's "assigned to me" view (ae-lexs/ai-software-factory#39; #92, D2). Assign yourself when you open the PR: `gh pr create --assignee @me`, or `gh pr edit <number> --add-assignee <login>` afterwards. Agent PRs get their assignee from the factory (ae-lexs/ai-software-factory#39).

**The `assignee-check` CI job enforces it** on every PR, and reruns when the PR is assigned or unassigned, so assigning a failed PR turns the check green without a new push. The rules are in [`scripts/assignee_check.py`](scripts/assignee_check.py) (decided on #92): at least one assignee, read from the event's `pull_request.assignees`, with no token or network call (D3). A payload it can't read fails closed. Run it locally with `make assignee-check PR=<number>` for an open PR (needs `gh`), or `make assignee-check ASSIGNEES_FILE=<file>` for a JSON list of user objects.

**An exception to "every check is one make target, run by the local hook, gate-check and CI alike":** an assignee exists only on GitHub. So the pre-commit hook and the factory's gate-check don't run this check. CI and `make assignee-check` do (#92, D4).

### PR Description Template

The template is [`.github/pull_request_template.md`](.github/pull_request_template.md); GitHub pre-fills it in every new PR. Its five headings, in order:

- **What**: one sentence on what the change does.
- **Why**: the context, linking the issue or spec.
- **How Tested**: the tests, checks and runs that prove it. Factory evidence (spec link, gate log, review) goes here.
- **Trade-offs**: alternatives considered, costs accepted, what is left open.
- **Rollout and verification**: the definition of done, the measurement plan, the flag (or "none" and why) and the rollback criteria, each linked to the spec.

**The `pr-body-check` CI job enforces it** on every PR, and reruns when the body is edited. The rules ([`scripts/pr_body_check.py`](scripts/pr_body_check.py), decided on #84):

- Every heading of the template is present, in the template's order. Extra headings are allowed.
- No section is empty. The template's prompts are HTML comments, so a section left unfilled counts as empty. A section that doesn't apply says "None" and why.
- Every claim item (a list item under What, How Tested, Trade-offs or Rollout and verification) has a link. Any of four forms counts:
  - an inline markdown link with a target, `[text](target)`;
  - a bare `https://` URL, in parentheses too;
  - an issue or PR reference, `#N` or `owner/repo#N`;
  - a bare commit SHA (7 to 40 lowercase hex characters, with a digit and a letter), alone or as `owner/repo@sha`.

  These don't count: anything in backticks (GitHub doesn't autolink it there), and a reference-style link `[text][ref]`. A fact with nothing to link, such as a local run, ends with `(no link: <reason>)`. The check prints how many escapes a body uses, so review sees them.

Run it locally before opening a PR with `make pr-body-check BODY=<file>`, or `make pr-body-check PR=<number>` for an open PR (needs `gh`).

**An exception to "every check is one make target, run by the local hook, gate-check and CI alike":** a PR body exists only on GitHub. So the pre-commit hook and the factory's gate-check don't run this check. CI and `make pr-body-check` do (#84, D3).

### Review Expectations

**Authors:**
- Respond to all comments
- Small, focused PRs get reviewed faster
- If you disagree, explain reasoning — be open to being wrong

**Reviewers:**
- Be specific: "This could leak goroutines because..." not "This looks wrong"
- Distinguish blocking issues from suggestions <!-- claims-check: not-a-claim -->
- Review within 24 hours when possible

## Code Review Checklist

### Correctness
- [ ] Does the code do what it claims?
- [ ] Are error cases handled?
- [ ] Are edge cases considered?

### Clarity
- [ ] Could someone understand this in 6 months?
- [ ] Is there unnecessary cleverness?

### Lifecycle & Ownership
- [ ] Do all goroutines have termination paths?
- [ ] Is context propagated correctly?
- [ ] Are resources cleaned up?

### Invariants
- [ ] Interfaces small and consumer-defined?
- [ ] Errors handled or returned, not both?
- [ ] Dependencies point inward?

## Commit Conventions

This project uses [Conventional Commits](https://www.conventionalcommits.org/). Every commit message follows this format:

```
<type>(<scope>): <description>

[optional body]

[optional footer(s)]
```

### Types

| Type | When |
|------|------|
| `feat` | New functionality |
| `fix` | Bug fix |
| `refactor` | Code change that neither fixes a bug nor adds a feature |
| `docs` | Documentation only |
| `test` | Adding or updating tests |
| `chore` | Build and tooling changes |
| `perf` | Performance improvement |
| `ci` | CI workflows and the checks they run |

### Scopes

A scope names a part of this repo. Omit it for a change that spans several. Only the scopes in this table pass the `pr-title-check` job; a new part of the repo adds its row in the same PR.

| Scope | Part of the repo |
|-------|------------------|
| `chatmgmt` | `cmd/chatmgmt`, `internal/chatmgmt` |
| `fanout` | `cmd/fanout`, `internal/fanout` |
| `gateway` | `cmd/gateway`, `internal/gateway` |
| `ingest` | `cmd/ingest`, `internal/ingest` |
| `schemactl` | `cmd/schemactl` |
| `auth` | `internal/auth` |
| `config` | `internal/config` |
| `domain` | `internal/domain` |
| `errmap` | `internal/errmap` |
| `events` | `internal/events` |
| `firestore` | `internal/firestore` |
| `observability` | `internal/observability` |
| `redis` | `internal/redis` |
| `secrets` | `internal/secrets` |
| `server` | `internal/server` |
| `api` | `api/` |
| `pkg` | `pkg/` |
| `proto` | `proto/` |
| `terraform` | `terraform/` |
| `dashboards` | `terraform/modules/dashboards` |
| `k8s` | `k8s/` |
| `docker` | `docker/`, `docker-compose.yaml` |
| `ci` | `.github/` |
| `hooks` | `.githooks/` |
| `scripts` | `scripts/` |
| `gitleaks` | `.gitleaks.toml`, `scripts/gitleaks-scan.sh` |
| `docs` | `docs/`, `README.md`, `CONTRIBUTING.md` |
| `adr` | `docs/adr` |

Examples:

```
feat(gateway): implement WebSocket connection handler
fix(ingest): handle idempotency-key conflict on duplicate sequence
refactor(domain): extract ChatID value object validation
docs(adr): add ADR-018 for rate limiting strategy
test(fanout): add integration test for Kafka consumer rebalance
ci: update golangci-lint to v2.3
chore(docker): optimize dev.Dockerfile layer caching
```

### Breaking Changes

Append `!` after the type/scope for breaking changes:

```
feat(proto)!: rename PersistMessage to IngestMessage

BREAKING CHANGE: Requires regenerating all proto stubs and updating
gRPC client calls in gateway service.
```

### Unacceptable Commit Messages

Commits must describe *what changed*, not *why you touched the code*:

```
fix stuff
WIP
addressing review comments
```

These will not pass review. Branch commits can be informal since PRs use squash-merge, but the squashed commit message must follow Conventional Commits format.

### Merge Strategy

PRs use **squash-merge** into `main`. The squashed commit message must follow Conventional Commits format. This keeps `main` history linear and each commit deployable. Branch commits can be informal — only the squash message matters.

The squash commit's subject is the PR title, and its message is the PR body. **The `pr-title-check` CI job enforces the title** on every PR, and reruns when the title is edited. The rules ([`scripts/pr_title_check.py`](scripts/pr_title_check.py), decided on #82):

- The title has the form `<type>(<scope>): <description>` or `<type>: <description>`, with an optional `!` before the colon.
- The type is in the Types table and the scope is in the Scopes table; the check reads both tables from this file.
- The description is not empty. There is no length cap.

Run it locally with `make pr-title-check TITLE='feat(gateway): …'`, or `make pr-title-check PR=<number>` for an open PR (needs `gh`). Like `pr-body-check`, it is an exception to "every check is run by the local hook, gate-check and CI alike": a PR title exists only on GitHub, and branch commits can be informal. CI and the make target run it (#82, D2).

## Terraform Standards

Terraform conventions mirror our Go standards: clarity over cleverness, explicit over implicit, minimal complexity for the current task.

For the complete Terraform standards — invariants, file structure, naming, variable/output design, tagging, state management, versioning, security, and validation tooling — see **[docs/standards/TERRAFORM.md](docs/standards/TERRAFORM.md)**.

**Key invariants** (see full list in the standards doc):

| Rule | Enforcement |
|------|-------------|
| No credentials in code or `.tfvars` — ever | Code review, trivy |
| Every variable/output has a `description` and `type` | tflint |
| Providers configured only in `environments/`, never in `modules/` | Code review |
| `.terraform.lock.hcl` committed; `.tfstate` never committed | `.gitignore` |

Validation: `terraform fmt`, `tflint`, `trivy`, `terraform validate` — all CI-blocking.

## CI/CD Pipeline

### Pull Request Checks

Every PR triggers the CI pipeline (ADR-014 §8.2). All stages must pass before merge:

1. `buf lint` + `buf breaking` + `make openapi-check` — proto style, backward compatibility, and a committed OpenAPI spec that matches what `proto/` generates (see [The OpenAPI spec](#the-openapi-spec))
2. `golangci-lint run` — static analysis (all linters above)
3. `make lint-arch` — arch-go layer rules (`arch-go.yml`; CI's Architecture job)
4. `go test -race` — unit tests with race detection
5. Integration tests (`go test -tags=integration`) are **not** a CI stage: no workflow runs them. Run `make test-integration` (after `make dev` starts the compose stack) before a PR that changes an adapter
6. `go build ./cmd/...` — compilation check
7. `docker build` — production image build verification
8. `terraform fmt -check -recursive` — formatting
9. `tflint --recursive` — linting + documentation enforcement
10. `trivy config terraform/` — security scanning
11. `terraform validate` — configuration validity
12. `gitleaks` — no secrets anywhere in the git history (separate workflow, `.gitleaks.toml`). Run `make hooks` once per clone to scan staged changes before each commit. CI runs `make scan` (`scripts/gitleaks-scan.sh history`; `make secrets-scan` is the same), so it fails on fewer commits scanned than history holds and on a shallow clone; the hook runs `make scan-staged` with `MAKEFLAGS`, `MFLAGS` and `GNUMAKEFLAGS` cleared, so a caller's `n` or `i` can't skip or hide the scan. The hook warns when your branch runs an older hook than `main` (`make hook-check`).
13. `branch-name-check` — the PR's head ref is `<type>/<issue>-<slug>` (separate workflow; see [Branch Names](#branch-names)).
14. `pr-body-check` — the PR body follows the template, every section filled, every claim linked (separate workflow, reruns on edit; see [PR Description Template](#pr-description-template)).
15. `pr-title-check` — the PR title is a Conventional Commits subject with a known type and scope (separate workflow, reruns on edit; see [Merge Strategy](#merge-strategy)).
16. `assignee-check` — the PR has at least one assignee (separate workflow, reruns on assign and unassign; see [Assignees](#assignees)).
17. `govulncheck` — RMP code calls no known vulnerability from the Go vulnerability database, unless a waiver allows it (separate workflow, also on every push to `main` and weekly; see [govulncheck](#govulncheck)).
18. `shared-scripts` — the shared copies match their factory source at the commit they pin, and every temp path fails closed (`scripts/tests/tmp.test.sh`) (separate workflow; see [Shared scripts](#shared-scripts) and [Temp paths](#temp-paths)).
19. `script-test` — every suite under `scripts/tests/` passes (`make script-test`), including those no other workflow runs: gitleaks-scan, hook-check, inspect and dashboard-check (separate workflow, also on every push to `main`; #52). Not a required check until an admin adds it.

### Enforcement claims

A line in this file or in `docs/standards/*.md` that says a rule is "enforced", "CI-enforced", "checked" or "blocking" names, in backticks, the CI job or the make target that enforces it (#89). A bare tool or command never counts on its own, even if the tool runs somewhere in CI: "CI-enforced (depguard)", "CI-enforced (`go test -tags=integration`)" and "the Go Lint job runs it" all fail; "CI-enforced (depguard, the `Go Lint` job)" passes. [`scripts/claims-check.sh`](scripts/claims-check.sh) fails on a line that names none, or names a tool that doesn't run (`NOT_RUN` in the script, one reason per entry). Run it with `make claims-check`; it is part of `ci-local` and `ci-fast`, and CI runs it in the `claims-check` job on every PR and push to `main`. Its fixtures are in `scripts/tests/claims-check.test.sh` (`make script-test`).

- **What counts** is a backtick span whose whole text is a job id or job name from `.github/workflows/` (`lint`, `Go Lint`), or `make <target>` where the target is in the `Makefile` and a workflow's `run:` line calls `make <target>`. A make target no workflow calls (`make test-integration`) fails: it exists, but nothing in CI runs it.
- **Exempt:** a line that says "Review-enforced", fenced code, and a line that isn't a claim but uses one of the words, marked `<!-- claims-check: not-a-claim -->` at its end or on the line before it.
- **Fails closed:** a missing or unreadable `Makefile`, workflow or doc, a `Makefile` with no target, a workflow folder with no workflow, or no `docs/standards/` folder, is exit 2.
- The `claims-check` job is not a required check yet; an admin adds it after this lands.

### CLAUDE.md

[`CLAUDE.md`](CLAUDE.md) is loaded into every Claude Code session, so it is a short entry point: what the repo is, where the rules live, "when you change X, read Y" pointers, and each hard rule in one line (#155). Detail lives in this file, `docs/standards/` or the execution plan, with a link from CLAUDE.md; CLAUDE.md never asks a session to read a document up front. [`scripts/claude-md-check.sh`](scripts/claude-md-check.sh) fails when CLAUDE.md is over 1,536 bytes or a document it links to doesn't exist. Run it with `make claude-md-check`; it is part of `ci-local` and `ci-fast`, and CI runs it in the `claims-check` job on every PR and push to `main`. Its fixtures are in `scripts/tests/claude-md-check.test.sh` (`make script-test`).

- **Links:** every pointer is an inline Markdown link, `[text](path)` on one line, to a repo path: relative, with no `..` segment, no space and no title; its `#anchor` is dropped and the path must exist. An http(s) link is counted, not fetched. An absolute path, another scheme, an angle-bracket target or an anchor alone is refused.
- **Shapes it doesn't read are refused**, so a link to a missing file can't pass unread: a reference definition anywhere (any `]:`, in a blockquote, a list or past a three-space indent), a link target that doesn't close on its line, an HTML link (any line with `<a` or `<img`, `href=` or `src=`, or a bare `href` or `src` ending the line, so a tag split across lines is refused), and a Claude Code `@path` import (any `@` followed by a non-space character, an email address included), which would load the file into every session (#157). Links and imports in code spans and fences are read like any other; a file name in backticks or plain text is not a link and is not read.
- **Fails closed:** a CLAUDE.md that is missing, unreadable, empty or holds a NUL byte, a read error, or a CLAUDE.md that links to no repo path, is exit 2.

### Tool versions

Every Go tool's version, and kubectl's, lives in one file, [`versions.env`](versions.env) (#113): one `NAME=value` line per tool, where the value is only letters, digits and `. _ + -`. Both Dockerfiles copy it and source it in the `RUN` that installs; CI adds its lines to `$GITHUB_ENV` in each job that installs a tool, and the `buf-action` steps take `BUF_VERSION` without its `v`; `scripts/govulncheck.sh` and `scripts/arch-check.sh` parse it with `scripts/lib/versions.sh`, never sourcing it. To upgrade one of those tools, change its line there and nowhere else. The other pinned tools keep their versions where they are used: Terraform (`docker/toolbox.Dockerfile` `TERRAFORM_VERSION` and the `terraform_version` input in `.github/workflows/ci.yaml`), tflint and terraform-docs (`.github/workflows/ci.yaml`), and the uv image (`UV_IMAGE` in each `scripts/*-check.sh` that runs a Python rule, and `scripts/govulncheck.sh`).

[`scripts/pin-check.sh`](scripts/pin-check.sh) (`make pin-check`, in `ci-local` and `ci-fast`, and a step of CI's `claims-check` job) reads `docker/` and `.github/workflows/` and fails on `@latest`, on `stable.txt`, and on a `go install` whose version is not a name from `versions.env`: a literal version is refused too. A trailing comment is cut, before a `go install` is read, only at a `#` that starts a word outside quotes, as the shell reads it. It fails closed on a missing, empty or malformed `versions.env`, on a name defined twice, and on a missing folder. Its fixtures are in `scripts/tests/pin-check.test.sh` and `scripts/tests/versions.test.sh` (`make script-test`). Out of its scope: Go itself (`golang:1.26-*` images and `setup-go`), GitHub Action versions, gcloud (apt), Terraform, tflint, terraform-docs, the uv image, and install forms other than `go install` (a `go run pkg@vX` or a `curl` of a release binary at a literal version is not refused; `@latest` and `stable.txt` are, on any line).

### govulncheck

[govulncheck](https://pkg.go.dev/golang.org/x/vuln/cmd/govulncheck) reports the known vulnerabilities in the Go vulnerability database that RMP's code can reach. **A called vulnerability fails the check:** one where a call path runs from RMP code to the vulnerable function. A vulnerable module or package that is imported but never called is listed and doesn't fail, as govulncheck's own exit code does (#94, D2).

**The `govulncheck` CI job enforces it** on every PR, on every push to `main`, and every Monday at 06:17 UTC, because a new advisory can arrive without a code change (#94, D4). Run it locally with `make govulncheck`. It scans a copy of the working tree, uncommitted changes included, and takes a few minutes on a cold cache; local runs keep a Docker volume, `rmp-govulncheck-go-cache` (`docker volume rm rmp-govulncheck-go-cache` frees it).

The scan runs in a pinned image ([`scripts/govulncheck.sh`](scripts/govulncheck.sh), #94 D1): govulncheck, buf and the protoc plugins at the versions in `versions.env` (#113), since `gen/` isn't committed and is generated first. Go is `1.26`, floating like the images RMP ships, because govulncheck judges the standard library by the Go that runs it. The rules are in [`scripts/govulncheck_check.py`](scripts/govulncheck_check.py); it reads `govulncheck -format json` and sets the exit code. Output it can't read fails closed.

**To fix a finding,** upgrade the module to the fixed version the check prints (`go get MODULE@VERSION`, then `go mod tidy`, in the toolbox), as #100 did.

**Waivers.** govulncheck can't suppress a finding ([golang/go#59507](https://github.com/golang/go/issues/59507)), so the check reads [`scripts/govulncheck-waivers.json`](scripts/govulncheck-waivers.json), a JSON list, `[]` for none. A waiver is allowed only for a called finding with **no tagged fix**: no fixed version, or one only at a pseudo-version. A finding with a tagged fix is upgraded, never waived. Each waiver has exactly these keys:

```json
[
  {
    "id": "GO-2026-5932",
    "reason": "fixed only at a pseudo-version; no tagged release of golang.org/x/crypto yet",
    "issue": "https://github.com/ae-lexs/realtime-messaging-platform/issues/<n>",
    "expires": "2027-01-31"
  }
]
```

The check fails on an expired waiver (after its `expires` day, UTC), an unused one (no called finding has that ID), and one for a finding with a tagged fix. A waiver missing a key, with an unknown key, or with an `issue` that isn't a GitHub issue link fails closed (#94, D2).

**An exception to "every check is one make target, run by the local hook, gate-check and CI alike":** the pre-commit hook and the factory's gate-check don't run this check. CI and `make govulncheck` do (#94, D5). It is a networked scan of a few minutes, and its result can change without a commit, when the database adds an advisory. [ADR-013 §7.3](docs/adr/ADR-013.md#73-dependency-security) (v1.1, #103) names govulncheck as the only dependency scanner, on the Go code; trivy scans the Terraform code for misconfigurations in CI's `Terraform Validate` job, and container images are not scanned (considered and deferred) (#94, D6).

### Shared scripts

Some scripts are copies of the AI Software Factory's own, so a fix lands once and both repos run the same code. Each copy carries one header line naming its source, `# shared-from: ae-lexs/ai-software-factory@<40-hex commit> <path>`: on line 2 after a shebang, otherwise on line 1. With that line removed, the copy is byte-identical to the source at that commit. `scripts/shared-drift-check.sh` checks every copy against its own pin, on every PR and push to `main` (the `shared-scripts` job). Copies may sit at different pins.

**Never edit a copy.** Change the factory's source first, then re-pin: copy the source at the new commit and update the header (#105). Standard: [Shared scripts](https://github.com/ae-lexs/ai-software-factory/blob/b93c3dffa5aaddaa6d94daec88c6dec17e59dd4b/standards/hooks-and-checks.md#shared-scripts).

### Temp paths

Every temp file or folder a script or test suite makes comes from the helper [`scripts/lib/tmp.sh`](scripts/lib/tmp.sh), a shared copy, and nothing else calls the system temp command (#105, from ae-lexs/ai-software-factory#68). Before #105, nine places nested the temp call inside `cd`'s arguments: when it failed, bash 3.2 (macOS `/bin/bash`) ran `cd ""` as a no-op and the cleanup trap removed the folder the script was started from.

- Source it once, near the top: `. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2` (`../lib/tmp.sh` from `scripts/tests/`).
- `tmp_dir VAR` makes a new empty folder; `tmp_file VAR [PARENT]` a new empty file. Each call stands alone on its own line, never inside `$( )`, backticks or a pipeline. Set the cleanup trap on the next line.
- On any failure the helper prints `tmp: FAILED CLOSED. <why>` and exits 2, so a trap never removes a path the helper didn't create.
- `scripts/tests/tmp.test.sh` runs every file that sources the helper with a temp command that always fails, from a sentinel folder, and requires a non-zero exit, that message and the sentinel unchanged. A new file that sources the helper needs a target there; the suite counts them. It runs in `make script-test` and the `shared-scripts` job.
- `scripts/mktemp-check.sh`, a shared copy of the factory's rule (#116, ae-lexs/ai-software-factory#118), fails when a tracked shell file other than the helper names the temp command anywhere (code, strings, comments), or when a helper call is not one plain call alone on its line: a trailing comment holding `;`, `&`, `|` or a backtick fails too, so put the comment on the line above. It runs as `make mktemp-check` (in `ci-local` and `ci-fast`) and as a step of the `shared-scripts` job, after `scripts/tests/mktemp-check.test.sh`. It is a heuristic; `tmp.test.sh` stays the guarantee. The `Makefile` is not a shell file, so the exceptions below are outside it.

**Exceptions:** the three single-file uses in the `Makefile` (`pr-body-check`, `pr-title-check` and `assignee-check` targets) keep `f="$$(mktemp "$${TMPDIR:-/tmp}/rmp.XXXXXXXX")"; trap 'rm -f "$$f"' EXIT`. The path is there because macOS's command ignores `TMPDIR` without one, and a sandboxed session can write only under `TMPDIR` (#162; tested by `scripts/tests/pr-targets.test.sh`). When the command fails, `rm -f ""` removes nothing (#105, D4).

### Production Apply Requirements

Production `terraform apply` requires:
1. `terraform plan` output reviewed by infrastructure owner
2. Plan saved to file, applied from that file (not re-planned)
3. Post-apply drift detection (scheduled nightly `terraform plan`)

### Immutable Artifacts

Docker images are tagged with the Git commit SHA. Images built in CI are the same images deployed to production — no rebuild between environments (ADR-014 §8.1).

## ADR Process

Every non-trivial design decision is documented as an Architecture Decision Record. See [README.md](README.md#architecture-decision-records) for the full ADR index.

### When to Write an ADR

- Introducing a new dependency or replacing an existing one
- Changing architectural boundaries or data flow
- Adding a new service or splitting an existing one
- Modifying consistency, ordering, or delivery guarantees
- Any change that could silently violate an existing ADR

### ADR Format

Follow the [MADR](https://adr.github.io/madr/) template with these required sections: Status, Date, Context and Problem Statement, Decision Drivers, Considered Options (with trade-off analysis), Decision Outcome, Consequences (positive, negative, deferred), and Confirmation (how to validate the implementation).

### Amending Existing ADRs

Later stages may extend but never silently violate earlier decisions (MVP Definition). If a new requirement conflicts with an existing ADR, the resolution is a new ADR that explicitly supersedes or amends the earlier one, documenting the rationale for the change.

### When a Contribution Appears to Violate a Rule

If a change improves correctness, observability, or failure handling but would violate an existing convention or ADR — **stop and propose an ADR first**. Do not work around the rule or submit a PR with a justification comment. Rules in this document are changed explicitly through the ADR process, never silently through precedent. This applies equally to the original author and to contributors.

## Further Reading

**Go:**

- [Go Senior-Level Handbook](https://github.com/ae-lexs/go-senior-level-handbook) — Our authoritative Go style guide
- [Effective Go](https://go.dev/doc/effective_go) — Official language patterns
- [Go Code Review Comments](https://github.com/golang/go/wiki/CodeReviewComments) — Common review feedback
- [Uber Go Style Guide](https://github.com/uber-go/guide) — Additional production patterns

**Terraform:**

- [HashiCorp Best Practices](https://developer.hashicorp.com/terraform/language/modules/develop) — Module development guide
- [Google Provider Documentation](https://registry.terraform.io/providers/hashicorp/google/latest/docs) — GCP resource reference
