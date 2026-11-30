---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#70
created: 2026-11-30
---

# Work item 70: review against the ticket

<!--
Review template v0.2. Lives at docs/work/70/review.md and is committed to the
Frontmatter: checked against schemas/review.schema.yaml (standards/artifacts.md).
Create the file with /factory-new (scripts/factory-new.sh review OWNER/REPO#N),
never by hand.
PR head before the merge (stages/review.md). Shape taken from RMP
docs/work/34/review.md and the review cycle on RMP #40 (attempt 1 failed
and went back to execute, so the Attempt field exists).

Rules:
- The reviewer is given the spec (the ticket) and the diff. State what else it saw.
- Every result cites a path, a commit, a check run or a command.
- Severity: critical (wrong or unsafe; blocks), important (a ticket promise not
  kept, a weakened check, a document not updated; blocks), nice-to-have (does not block).
- "Raise the bar" is separate: improvements beyond the ticket, never blocking.
-->

**Spec source:** issue #70 (ticket template v1, `spec.md` schema_version 1). **Diff:** PR #72, `main...ceabd52` (red `21f25fc`, green `ceabd52`).
**Reviewer:** fresh-context Claude reviewer, 2026-11-30, context given: spec, diff, PR body, review lenses; also read the PR head checkout (read-only), issue #70 comments and PR #72 checks with read-only `gh`. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | All present. Context cites evidence records E1-E6 and a pinned commit (`8b3e631`). |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | D1 (a, with its condition) and D2 (a) cited to issue #70 comment 7267042722; the base mapping cited to 7266782310. One item is flagged as an extension (Go `context.Canceled` under D1's condition), assessed below. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Rows 1-4 tagged pre-merge / test env, each naming an artifact; row D present (`docs/features/README.md`; no ADR, with the reason). |

**Grade:** usable as is. Minor: Proposed solution 3 places the tests "in `internal/errmap/grpc_test.go`"; they landed in a new sibling file `grpc_context_test.go` under the named test, which is equivalent.

## Diff stat

`git diff --stat 8b3e631 ceabd52`: 15 files, +545 / -65.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Mapper | `internal/errmap/grpc.go` | yes |
| Mapper tests | `internal/errmap/grpc_test.go` (signature only), `internal/errmap/grpc_context_test.go` (new) | yes (new file instead of `grpc_test.go`; same test name) |
| Handler call sites (36) | `internal/chatmgmt/port/chat_handler.go` (22), `authenticated_chat.go` (10), `auth_handler.go` (4) | yes |
| Port test | `internal/chatmgmt/port/context_status_test.go` (new) | yes |
| Dashboard check | `scripts/dashboard-check.sh`, `scripts/tests/dashboard-check.test.sh`, 5 fixtures `scripts/tests/fixtures/dashboard/fault-rule-*.json` | yes |
| Docs | `docs/features/README.md` | yes (row D) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `21f25fc` (tests and fixtures only, 9 files) | Reproduced by the reviewer from `git archive 21f25fc` in the toolbox container: `internal/errmap` build failed (`too many arguments in call to errmap.ToGRPCError/ToGRPCStatus`); `internal/chatmgmt/port` `TestHandlersMapErrorsWithTheirRequestContext` failed on "cancelled request, downstream Canceled" (got 13 INTERNAL, want 1) and "live request, Go DeadlineExceeded" (got 13, want 4); `dashboard-check.test.sh` 9 passed, 4 failed. Matches the PR body. | yes (`21f25fc` is the parent of `ceabd52`) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| Signature `ToGRPCStatus(ctx, err)` / `ToGRPCError(ctx, err)` | `internal/errmap/grpc.go` L84, L127 | holds |
| 36 handler call sites pass their own `ctx` | `grep` of `ToGRPCError(` outside `internal/errmap`: 22 + 10 + 4 = 36, every one `(ctx, err)`; no other production caller; `go vet ./...` clean | holds |
| No `ctx` shadowed or replaced at a call site | No `ctx =` / `ctx :=` in the three production port files. `ChatHandler` receives `authCtx` = `context.WithValue(ctx, …)` (`authenticated_chat.go` L132), which inherits the request's `Err()`, so its 22 sites see the request's done state | holds |
| `authenticated_chat.go`: refusal mapped with the request `ctx`, not the nil `authCtx` | All 10 methods: `authCtx, err := s.authenticate(ctx)`; refusal `errmap.ToGRPCError(ctx, err)`; delegate `s.inner.X(authCtx, req)` | holds (but see F1: the test does not pin it) |
| Rule, request context done: cancellation of either form -> `CANCELLED`, deadline of either form -> `DEADLINE_EXCEEDED`, ahead of a joined domain error | `grpc.go` L88-L96, before the domain loop L97-L101; test rows "cancelled/expired request, …" incl. both joined rows | holds |
| Rule, live: domain mappings first, then a deadline of either form -> `DEADLINE_EXCEEDED`, a cancellation stays `INTERNAL` | `grpc.go` L97-L106; rows "live request, …" | holds |
| Go context error vs downstream gRPC status error both recognised | `cancellationOrDeadline` L112-L121: `errors.Is` for the Go form, `errors.As` to `interface{ GRPCStatus() *status.Status }` for the downstream form. Reviewer's extra case: a wrapped gax `*apierror.APIError` (what Google client libraries can return) is also found, since it implements `GRPCStatus()` | holds |
| `errors.As` finds a status inside `errors.Join` | Go's `errors.As` walks `Unwrap() []error` depth-first; rows "joined downstream deadline + Unavailable" pass. It returns the FIRST status in the tree only (F3) | holds, with F3 |
| A status error cannot be misclassified as a domain error | No domain sentinel implements `GRPCStatus`, and `errors.Is(statusErr, domain.X)` is false, so a downstream status reaches only the context branch or `INTERNAL`. No production code outside `errmap` constructs `status.Error` (grep `internal`, `cmd`). The double-wrapped domain errors (`auth_logout.go` L28, `auth_refresh.go` L31, `authenticated_chat.go` L108) wrap validator errors, which carry no context error | holds |
| `PermissionDenied` and other downstream codes stay `INTERNAL` | `grpc.go` L106; rows "cancelled/live request, downstream PermissionDenied stays INTERNAL" | holds |
| Generic messages | `"request cancelled"`, `"deadline exceeded"`; `TestToGRPCStatusKeepsDownstreamDetailOut` | holds |
| Nil-context guard (nil = live) | `grpc.go` L89 `ctx != nil &&`; `TestToGRPCStatusNilContextIsLive` | holds |
| D1 "test both cases" (downstream `CANCELLED` with request done vs live) | unit rows "cancelled request, downstream Canceled" (`CANCELLED`) and "live request, downstream Canceled stays a server error" (`INTERNAL`); port rows of the same pair through `AuthenticatedChatServer` -> `ChatHandler` -> `ChatService` | holds |
| D2 precedence, decided by the request context; OTP path still fails closed | Joined rows: done -> context code, live -> `UNAVAILABLE`. OTP joins at `auth_request_otp.go` L48, `auth_verify_otp.go` L93, L105 still return an error; only the code changes | holds |
| Dashboard check: gRPC fault matcher includes `DEADLINE_EXCEEDED`, excludes `CANCELLED`; REST includes 504, excludes 499; PromQL-style anchoring | `scripts/dashboard-check.sh` L45-L61: `test("^(" + $re + ")$")`, both paths, a missing matcher fails closed (`no gRPC/REST status matcher`). Real template passes; reviewer mutations of the real template (CANCELLED added to the gRPC regex; `499|5..` on REST) both refused, exit 1 | holds, with F2 and F4 |
| Template queries unchanged | no diff under `terraform/` | holds |
| Tests green | Reviewer: `go test -race -count=1 ./internal/errmap/ ./internal/chatmgmt/port/` ok; `go vet ./...` clean; `dashboard-check.test.sh` 13 passed, 0 failed. PR #72 checks at `ceabd52`: Unit Tests, Go Lint, Build, gitleaks, adr-amendment and the rest SUCCESS | holds |
| PR body: no local paths, vault paths, wiki-links or private note names | a grep of `pr-body.md` for wiki-link brackets, home and temp paths, scratch and vault mentions, and note file names: no match | holds |

### The flagged extension: Go `context.Canceled` with a live request context stays `INTERNAL`

It follows from the recorded decisions. Alexis's D2 wording is "the context error wins, **decided by the request context being done**", which already ties the context error (the Go form included) to the request's state; D1's reason (a cancellation the caller didn't make is a server error) applies unchanged to the Go form, which arises from a server-side cancel (an `errgroup`, a shutdown, a derived context cancelled by our own code). The alternative (map a live Go `context.Canceled` to `CANCELLED`) would drop a server-caused failure out of the server-fault tile, which is the opposite of #70's aim. The extension errs toward visibility and is tested (row "live request, Go Canceled stays a server error"). Rank: **nice-to-have**, an acknowledgement for Alexis, no change (F5).

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | D1 and D2 answered by Alexis on the issue | issue #70 comment "Decisions recorded (Alexis, 2026-11-30)": D1 a with its condition, D2 a | yes |
| 2 | Mapping, call sites, dashboard check, red then green; required checks green | red `21f25fc` reproduced failing; green `ceabd52`; PR #72 checks SUCCESS | yes |
| 3 | `review.md` on the PR head, no open critical or important | this file (to be committed by the factory) | pending commit |
| D | Documents: `docs/features/README.md` | `docs/features/README.md` L34 (new bullet "Cancelled and timed-out calls (#70)"): done -> `CANCELLED`/499 and `DEADLINE_EXCEEDED`/504 ahead of a joined domain error; live -> domain first, deadline still `DEADLINE_EXCEEDED`, a cancellation the caller didn't make `INTERNAL`; the tile counts 504/`DEADLINE_EXCEEDED`, not 499/`CANCELLED`, pinned by `dashboard-check.sh`. Matches `grpc.go` L84-L107 and `dashboard-check.sh` L45-L61 | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | `internal/chatmgmt/port/context_status_test.go` L55 generates an RSA key but never compares one; assertions compare `codes.Code` only |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | nice-to-have | `TestAuthRefusalUsesTheRequestContext` does not pin what its name and the PR body ("A test pins it") say. A refusal error is always `ErrUnauthorized` with no context error inside, so mapping it with the nil `authCtx` gives `UNAUTHENTICATED` too (the nil guard treats nil as live). Failure scenario: a later edit changes the 10 refusal sites to `ToGRPCError(authCtx, err)`; the test still passes. | `internal/chatmgmt/port/context_status_test.go` L114-L122. Reviewer mutation in a container copy (`sed` all 10 sites in `authenticated_chat.go` to `authCtx`): both port tests PASS | open: reword the test comment and PR body to "no panic, still UNAUTHENTICATED", or drop the claim; there is no observable difference to pin today |
| F2 | nice-to-have | The fault-rule pin selects tiles by `title` prefix `Errors: server-fault`. A tile retitled in the template drops out of the check silently, and the template still passes. Failure scenario: the tile is renamed "Server faults …" and `CANCELLED` is added to its regex; `make script-test` stays green. | `scripts/dashboard-check.sh` L48. Reviewer mutation `mut/renamed-cancel.json.tftpl` (retitled + `CANCELLED`): `dashboard-check: ok`, exit 0 | open: have `dashboard-check.test.sh` assert the template has at least one server-fault tile (e.g. a count printed by the check), or key the selection on something structural |
| F3 | nice-to-have | `errors.As` returns only the first `GRPCStatus` in the tree, so a join whose first status has another code hides a later `Canceled`/`DeadlineExceeded`. Failure scenario: `errors.Join(status(PermissionDenied), status(Canceled))` with a cancelled request -> `INTERNAL`, not `CANCELLED`. No production path joins two status errors today. | `internal/errmap/grpc.go` L116. Reviewer extra case (scratch test run in a container copy): `INTERNAL "internal error"` | open: optional; walk the tree (or document "first status wins") |
| F4 | nice-to-have | `problems+="$(…)"` appends the second jq output to the first without a newline (command substitution strips it), so when both checks find problems the last line of one and the first of the other print as one line. Exit code unaffected. | `scripts/dashboard-check.sh` L45. Reviewer mutation `mut/both.json.tftpl`: "...unquoted label key)Errors: server-fault ratio ...: gRPC CANCELLED must not count..." on one line | open: `problems+=$'\n'"$(…)"` (the following `sed '/^$/d'` already drops blank lines) |
| F5 | nice-to-have | The flagged extension (Go `context.Canceled` with a live request -> `INTERNAL`) follows from D2's "decided by the request context being done" and D1's reasoning, and errs toward counting the event as a server fault. Needs Alexis's acknowledgement only. | `grpc.go` L102-L106; row "live request, Go Canceled stays a server error"; issue #70 decision comment | open: acknowledge; no code change recommended |

No critical or important findings.

## Raise the bar (not blocking)

- Only `ListChats` is exercised end to end; the other 35 call sites are protected by the compiler (a `ctx` must be passed) but not against `context.Background()` or a stale context. A table test over every `ChatMgmtServer` and `AuthService` method with a cancelled request context, or a `ruleguard`/grep check that the first argument of `errmap.ToGRPCError` is the handler's `ctx`, would pin all 36.
- When the request is done, the code is chosen by the error's form, not by `ctx.Err()`: a request past its deadline whose downstream error says `Canceled` reports `CANCELLED` and leaves the fault tile (reviewer extra case: expired request + Go `context.Canceled` -> `CANCELLED`). This is what the recorded rule says; worth watching in measurement 2, since grpc-go's server context can end as `Canceled` when the client's own deadline fires first and it resets the stream.
- The fault-rule check reads only the first status matcher per path in a tile (`| first`); a tile with a second gRPC dataset that counts `CANCELLED` would pass. Checking every matcher costs one `all`.
- The client-error tile (`4..`; gRPC `!~ OK|…faults`) now receives `CANCELLED`/499; a sentence in `docs/features/README.md` saying so would complete the picture for dashboard readers.
- `docs/tbd/PR0-DECISIONS.md` L310-L312 still shows the one-argument `ToGRPCStatus(err)`. It reads as a historical decision record, so leave it, or add a one-line pointer to #70.
- `status.New(m.code, err.Error())` for domain errors still sends wrapped detail to clients (reviewer extra case: "authentication required: context canceled"). Pre-existing and out of scope, but at odds with the "never expose internal error details" comment a few lines below.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: <check run link>

## Changelog

| Date | Change |
|---|---|
| 2026-11-30 | Review attempt 1 of PR #72 against #70: pass; F1-F5 nice-to-have. |
