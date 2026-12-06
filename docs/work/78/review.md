---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#78
created: 2026-12-06
---
# Work item 78: review against the ticket

**Spec source:** issue #78 (spec of 2026-12-06, decisions D1-D5). **Diff:** PR #126, `main...f677e89` (base `8ee9e14`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, context packet, diff, PR body, lenses. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, plus References and Changelog. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. D1-D5 are cited to the issue comment (agent-merge queue rule); none open. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1-3 tagged pre-merge / test env; row D names ADR-006 v1.5. |

**Grade:** usable as is. One weakness carried into the tests: the test plan row "replaced when not a UUID, too long, empty" does not ask for a value of canonical length that fails to parse, which is the only input that exercises the parse check (see F1).

## Diff stat

8 files, +233 / -9.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Middleware, wiring, tests | `internal/server/request_id.go`, `request_id_test.go`, `instrument.go`, `server.go` | yes |
| Context accessor | `internal/requestid/requestid.go` (new) | yes: spec solution item 1 names it, though the context packet's Pn list omits it |
| REST error body | `internal/chatmgmt/port/rest_error.go`, `rest_error_test.go` | yes |
| Document | `docs/adr/ADR-006.md` | yes |
| Nothing in `internal/errmap`, `internal/domain`, proto | | yes |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `f5b3cb1` | `withRequestID` is a pass-through stub at that commit (`git show f5b3cb1:internal/server/request_id.go`); commit message records 12 `TestRequestID` subtests failing, `flag_on_request_id` failing, `flag_off_request_id` passing. The 12 matches the subtest count in the test file. | yes: `f5b3cb1` -> `ff92545` (green) -> `22da734`, `f677e89` (ADR) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| D1: one middleware, outermost, on every service's HTTP handler | `internal/server/instrument.go:40-41` (`withRequestID(instrumentHTTP(...))`), used at `internal/server/server.go:118`. `git grep 'http.Server{'` over `cmd internal pkg` finds only `server.go:117`, so every service's HTTP traffic passes through it. | holds |
| Header set before the handler runs, so error responses carry it | `internal/server/request_id.go:31` sets it on `w.Header()` before `h.ServeHTTP`; otelhttp's wrapped writer shares the same header map, so the order versus otelhttp is correct. Not covered: responses `net/http` writes before any handler runs (malformed request line, 431), see N2. No WebSocket or hijack path exists in the repo today (`git grep` for `websocket`, `Hijack`, `Upgrade(` is empty), so no 101 path can lose it yet. | holds |
| D2: only a canonical 36-char UUID is echoed, lower-cased; anything else replaced by a new UUIDv4 | `request_id.go:39-47`. google/uuid v1.6.0 `Parse` at length 36 requires `-` at 8, 13, 18, 23 and a hex digit (either case) at each of the other 32 positions; no other 36-char form is accepted, so length + Parse = canonical form, case-insensitive. Braced (38), `urn:uuid:` (45) and dash-less (32) are stopped by the length check. Lower-casing gives the canonical output form. Any version and the nil UUID are accepted (PR trade-off states this). Header injection: the echoed value is only `[0-9a-f-]` or a generated UUID. Verified by probe: `zzzzzzzz-zzzz-zzzz-zzzz-zzzzzzzzzzzz` -> replaced; mixed-case UUID -> lower-cased. | holds in code; **not proven by the tests** (F1) |
| Context value equals header | `request_id.go:27-32`: one `id` variable feeds both; test `request_id_test.go` (`assertGenerated`, "a canonical UUID is echoed") asserts it. | holds |
| D3: no access log or tracer added | Diff adds none. | holds |
| D4: with the flag on, `error.request_id` from the request context | `internal/chatmgmt/port/rest_error.go:39`, field at `:49`. grpc-gateway's `HandlerServer` registration (`cmd/chatmgmt/main.go:203`) derives its ctx from `req.Context()`, as does the mux's routing-error path, so the middleware's value reaches the handler. Test: `rest_error_test.go:123-141` asserts it equals the context ID. | holds |
| D4: flag off unchanged, byte for byte | `rest_error.go:29-30`: flag off returns `runtime.DefaultHTTPErrorHandler` itself, so the new code never runs. Test `rest_error_test.go:143-154` compares to grpc-gateway's default body with an ID in the context. | holds |
| Tests pass | Re-run: `go test -race -count=1 ./internal/server/ ./internal/chatmgmt/port/ ./internal/requestid/` on `f677e89`: ok, ok, no test files. | holds |
| CI 22/22 green; adr-amendment passes on head | `gh pr checks 126` on head `f677e89`: 22 pass, `adr-amendment` pass. Three further rollup entries are CANCELLED runs of the Assignee, PR Body and PR Title workflows, superseded by runs that pass. | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Middleware and accessor, red then green; required checks green | `f5b3cb1` then `ff92545`; 22 checks pass on `f677e89` | yes, but the tests miss the parse branch (F1) |
| 2 | `request_id` in the flag-on envelope | `rest_error.go:39,49` | yes |
| 3 | No test-env item (#76 is the live gate) | n/a | n/a |
| D | Documents: ADR-006 v1.5 | `docs/adr/ADR-006.md`: header line, §1.3 note (L222), §1.5 step 2 (L286, v1.4 sentence struck and replaced), Changelog row v1.5. The published file is byte-identical to the vault source of record (diffed). Text matches the code: canonical form, 36 chars, lower-cased, braced/urn/dash-less replaced, `error.request_id` = response header, `details` still not written. | yes, with one over-broad sentence (N2) |

## Public artifacts

- PR body: no local or private filesystem paths, no wiki-links. Every checkable claim links a commit, a file at the head SHA, the issue comment or the checks page; the local runs carry `(no link: ...)` with a reason.
- PR body inaccuracies (N3): the `internal/requestid` bullet cites D3, but D3 is "no access log or tracer"; the package is spec solution item 1. "header on a 500 and on `/healthz` through the real handler chain": only `/healthz` goes through `httpHandler` (`request_id_test.go:96-103`); the 500 case uses `withRequestID` alone (`:91-94`).
- ADR-006 says "maintainer's private design vault" as before; no path is published.

## ADR amendments

ADR-006 v1.5: the struck v1.4 sentence is kept (struck through) next to the new text; the Amended and Published header lines are updated; the Changelog row gives reason, evidence (issue comment link) and marks it a security change. The §1.3 table row still reads "(UUIDv4)" while the note accepts any UUID version in canonical form; the note governs, and the PR body's trade-off states it (N4). The cross-cutting table (L161, "responses echo it") is not amended; the §1.3 note qualifies it.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no key types in the diff |
| L2 A PR claim without a link to its source | no | each claim links or carries `(no link: reason)`; two links point at the wrong decision or overstate a test (N3) |
| Known failure classes K1-K5 | no repeat | K1: unexpected header input is refused (replaced), not passed through; K2-K5 (make, shell sequencing) do not apply to this diff |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | **The UUID parse check, the guard that makes echoing safe, is not exercised by any test.** Every "replaced" case in `TestRequestID` has a length other than 36 (empty 0, CRLF text 21, braced 38, urn 45, too long 72, dash-less 32; `request_id_test.go:77-84`), so all are stopped by the length check at `request_id.go:40` and none reaches `uuid.Parse` at `:43`. Mutation probe: with the Parse check deleted, `TestRequestID` still passes, and `zzzzzzzz-zzzz-zzzz-zzzz-zzzzzzzzzzzz` (or any 36 client-chosen bytes) is echoed into the response header and the error body. D2's central claim ("a value that is not a UUID is replaced, never echoed") is therefore true in the code but not proven by the tests. | Probe on a scratch copy of `f677e89`: Parse removed, `go test -run TestRequestID ./internal/server/` -> PASS; probe test showed the 36-char non-hex value returned as is. Restored code returns `""` for it. | Add replaced cases of exactly 36 characters that fail to parse: non-hex digits (`zzzzzzzz-...`), dashes in the wrong places (e.g. `550e8400e-29b-...`), and 36 characters holding header-hostile bytes (`;`, spaces, `,`). Confirm each fails against a mutant without the Parse call. |

No critical findings. One important finding (F1).

### Nice-to-have

| # | Finding | Evidence |
|---|---|---|
| N1 | The spec's test plan says `TestRESTErrorBody/flag_on` proves "`error.request_id` equals the response's `X-Request-ID`". The test injects the ID into the context and compares with that constant; it never reads a response header, since the bare gateway mux does not set one. The equality holds by composition (same `id` variable at `request_id.go:27-32`, plus "context equals header" in `TestRequestID`), but no test runs the REST mux under `httpHandler` and compares body to header. | `rest_error_test.go:123-141` |
| N2 | ADR-006 v1.5 Changelog and the PR say "every HTTP response of every service carries `X-Request-ID`". Responses `net/http` writes before calling the handler (400 on a malformed request line or header, 431 on oversized headers) cannot carry it. Qualify as "every response a service handler writes", or note the exception. | `docs/adr/ADR-006.md` L2880; `request_id.go:31` runs only inside the handler |
| N3 | PR body: the `internal/requestid` bullet links D3 (logs and traces), not the decision it implements (spec solution item 1); "header on a 500 ... through the real handler chain" overstates the 500 test, which runs `withRequestID` alone. | `pr-body` What bullet 2; How Tested bullet 2; `request_id_test.go:91-94` |
| N4 | ADR-006 §1.3 table row still says "(UUIDv4)" for the request header while the v1.5 note accepts any version (nil UUID included). Say "any UUID version" in the note so the row and the note cannot be read as conflicting. | `docs/adr/ADR-006.md` L218, L222 |

## Raise the bar (not blocking)

- A client-supplied ID is not unique: two clients (or one client reusing an ID, or the nil UUID) share it. When an access log or tracer arrives (D3), consider logging a server-generated ID alongside the client's, so an operator never correlates two requests by a client-chosen value.
- When the gateway gains a WebSocket endpoint, check the library writes `w.Header()` on the 101 response (a library that writes the handshake itself on the hijacked connection and takes only an explicit response-header argument would drop `X-Request-ID`); add a test then.
- A table-driven unit test of `clientRequestID` alone (canonical, mixed case, each non-canonical form at each length) would document the accepted grammar more directly than going through the handler.
- `requestid` has no test file; a two-line test that an empty ID reads as absent (`FromContext` returns `ok=false`) pins the behaviour `rest_error.go` relies on for `omitempty`.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (F1 open)
- [x] Every document in the definition of done updated and matching the code
- [x] Head green before this commit: 22/22 checks on `f677e89` (https://github.com/ae-lexs/realtime-messaging-platform/pull/126/checks)

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #126 against #78. |

**Verdict: FAIL**
