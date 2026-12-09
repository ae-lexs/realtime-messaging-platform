---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#78
created: 2026-12-09
---

# Work item 78: review against the ticket

**Spec source:** issue #78 (spec of 2026-12-06, decisions D1-D5). **Diff:** PR #126, `main...ecea314` (whole PR; `main` merged in at `10a34dc`, so the PR diff is 9 files, +368 / -9).
**Reviewer:** fresh-context Claude reviewer, 2026-12-09, context given: spec, context packet, whole-PR diff, PR body, review attempt 1, review template, lenses. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, plus References and Changelog. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. D1-D5 cite the issue comment (https://github.com/ae-lexs/realtime-messaging-platform/issues/78#issuecomment-7463171473) under the agent-merge queue rule; the split from #44 cites #44 D4 a. None open. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1-2 pre-merge, item 3 test env (none, #76), row D names ADR-006 v1.5. |

**Grade:** usable as is. (The test-plan gap attempt 1 noted, no canonical-length non-UUID case, is now covered by the tests; see F1 below.)

## Diff stat

`git diff --stat main...ecea314`: 9 files, +368 / -9.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Middleware, wiring, tests | `internal/server/request_id.go`, `request_id_test.go`, `instrument.go`, `server.go` | yes |
| Context accessor | `internal/requestid/requestid.go` (new) | yes (spec solution item 1) |
| REST error body | `internal/chatmgmt/port/rest_error.go`, `rest_error_test.go` | yes |
| Document | `docs/adr/ADR-006.md` | yes |
| Work item | `docs/work/78/review.md` (attempt 1) | yes (factory artifact) |

Since attempt 1 (`f677e89`), the only change to the PR's own files is `ecea314` (test only, +17 in `request_id_test.go`); the merge `10a34dc` brings `main`'s `6e68f14` and touches none of the PR's files.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `f5b3cb1` | `withRequestID` a pass-through stub; commit message records the 12 then-existing `TestRequestID` subtests and `TestRESTErrorBody/flag_on_request_id` failing, `flag_off_request_id` passing (checked in attempt 1). | yes: `f5b3cb1` -> `ff92545` (green) -> `22da734`, `f677e89` (ADR) |
| `ecea314` (F1 fix, test only) | Red by mutation, reproduced here: on a scratch copy of `ecea314` with the `uuid.Parse` check removed from `clientRequestID`, `go test -count=1 -v -run TestRequestID ./internal/server/` fails exactly the three new subtests (`replaced: 36 chars, not hex`, `... dashes misplaced`, `... header-hostile bytes`) and passes the other 12. Restored, all 15 pass. | n/a (the code under test predates it; a mutant is the only possible red for a test added after green) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| D1: one middleware, outermost, on every service's HTTP handler | `internal/server/instrument.go` `httpHandler` = `withRequestID(instrumentHTTP(...))`; `server.go` `http.Server{Handler: httpHandler(...)}` is the only HTTP server construction (attempt 1's grep; unchanged since). | holds |
| Header set before the handler runs | `request_id.go` `withRequestID`: `w.Header().Set` before `h.ServeHTTP`. | holds |
| D2: only a canonical 36-char UUID echoed, lower-cased; anything else replaced by a new UUIDv4 | `request_id.go` `clientRequestID`: length 36, then `uuid.Parse`, then `strings.ToLower`. Now proven by tests on both guards: length (6 cases of other lengths) and Parse (3 new 36-char cases, each asserting `require.Len(v, canonicalUUIDLen)` so it cannot drift off the Parse branch). | holds, and tested (F1 closed) |
| Context value equals header | `withRequestID` uses one `id` for both; `assertGenerated` asserts `got == seen`. | holds |
| D3: no access log or tracer added | none in the diff | holds |
| D4: flag on, `error.request_id` from the request context | `rest_error.go` `restErrorHandler` reads `requestid.FromContext(ctx)`; `restError.RequestID` `json:"request_id,omitempty"`; `rest_error_test.go` `flag_on_request_id`. | holds |
| D4: flag off unchanged, byte for byte | flag off returns `runtime.DefaultHTTPErrorHandler` itself; `flag_off_request_id` compares to the default body with an ID in context. | holds |
| Tests pass | `go test -race -count=1 ./internal/server/ ./internal/chatmgmt/port/ ./internal/requestid/` on a scratch copy of `ecea314` (golang:1.26-bookworm): ok, ok, no test files. 15 `TestRequestID` and 8 `TestRESTErrorBody` subtests pass. | holds |
| CI green on head | `gh pr checks 126` on `ecea314`: 22/22 pass, `adr-amendment` and `pr-body-check` included; PR mergeable. | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Middleware and accessor, red then green; required checks green | `f5b3cb1` red, `ff92545` green, `ecea314` adds the Parse-branch cases; 22/22 checks on `ecea314` | yes |
| 2 | `request_id` in the flag-on envelope | `rest_error.go` `restError.RequestID`, set in `restErrorHandler` | yes |
| 3 | No test-env item (#76 is the live gate) | n/a | n/a |
| D | Documents: ADR-006 v1.5 | `docs/adr/ADR-006.md`: Amended/Published header lines at v1.5; §1.3 note under the table (replacement rule); §1.5 step 2 v1.4 sentence struck and replaced; Changelog row v1.5 with reason, evidence link, security change. Byte-identical to the maintainer's source of record (compared). Text matches the code. | yes (two wording nits carried over, N2 and N4) |

## Public artifacts

- PR body (as on the PR; matches the packet copy): no local or private filesystem paths, no wiki-links, no private names. The design source is referred to only as in ADR-006's own header ("maintainer's private design vault"), unchanged from earlier versions.
- PR body claims vs code: "kept only when it is 36 characters and parses as a UUID (lower-cased)" matches `clientRequestID`; "15 subtests" matches the run; "Test-only: no production code changed" matches `git show --stat ecea314` (one test file); "a 500 (the middleware alone) and on `/healthz` (through the real handler chain)" now states the test accurately (attempt 1's N3 closed); the `internal/requestid` bullet now cites spec solution item 1, not D3 (N3 closed); the opening sentence now says "every response a service's handler writes" (attempt 1's N2 closed for the PR body).
- Links: all 16 distinct github.com URLs return 200. Each names the right thing: code-file links are pinned to `f677e89`, whose versions of those files are identical to the head's (`git diff --stat f677e89 ecea314` touches only `request_id_test.go` among PR files, and that file is linked at `ecea314`); the review link is attempt 1 at `f29bd06`; the merge link `10a34dc` is a short SHA that resolves.

## ADR amendments

ADR-006 v1.5 unchanged since attempt 1: struck v1.4 sentence kept next to the new text, header lines updated, Changelog row complete, `adr-amendment` passes on the head. Carried-over nits N2 and N4 below; neither blocks.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no key types in the diff |
| L2 A PR claim without a link to its source | no | every checkable claim links a commit, a pinned file, the issue comment, the review or the checks page; the three local runs carry `(no link: ...)` with a reason a reader can judge |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 (attempt 1) | important | No test reached the `uuid.Parse` check. | `ecea314` adds three 36-character non-UUID cases with a length assertion. Mutation probe on a scratch copy of `ecea314`: Parse check removed -> exactly those three subtests fail, the other 12 pass; restored -> 15/15 pass. | **closed** |

No critical or important findings.

### Nice-to-have

| # | Finding | Evidence |
|---|---|---|
| N1 (carried) | `TestRESTErrorBody/flag_on_request_id` compares `error.request_id` with the ID injected into the context, not with a response's `X-Request-ID`; the spec's test-plan wording ("equals the response's `X-Request-ID`") holds only by composition with `TestRequestID`'s context-equals-header check. | `internal/chatmgmt/port/rest_error_test.go` `flag_on_request_id` |
| N2 (carried, partly closed) | The PR body is now qualified ("every response a service's handler writes"), but ADR-006's v1.5 Changelog row still says "every HTTP response of every service carries `X-Request-ID`"; responses `net/http` writes before any handler (400 on a malformed request line, 431) cannot carry it. | `docs/adr/ADR-006.md` L2880 |
| N4 (carried) | ADR-006 §1.3 table row still reads "(UUIDv4)" while the v1.5 note accepts any canonical UUID (any version, nil included); the note governs, but saying "any UUID version" in it would remove the apparent conflict. | `docs/adr/ADR-006.md` L218, L222 |

(Attempt 1's N3, PR-body inaccuracies, is closed.)

## Raise the bar (not blocking)

- A table-driven unit test of `clientRequestID` alone (canonical, mixed case, each non-canonical form at each length, both guards) would document the accepted grammar more directly than going through the handler.
- `internal/requestid` has no test file; a short test that an empty ID reads as absent (`FromContext` returns `ok=false`) pins the behaviour `rest_error.go` relies on for `omitempty`.
- A client-supplied ID is not unique (reuse, nil UUID). When an access log or tracer arrives (D3), consider recording a server-generated ID next to the client's.
- When a WebSocket endpoint lands, test that the 101 response still carries `X-Request-ID`.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [x] Head green before this commit: 22/22 checks on `ecea314` (https://github.com/ae-lexs/realtime-messaging-platform/pull/126/checks)

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #126 against #78 (FAIL, F1). |
| 2026-12-09 | Review attempt 2 of PR #126 against #78, head `ecea314`: F1 closed (mutation probe), N3 closed, N1/N2/N4 carried as nice-to-have. |

**Verdict: PASS**
