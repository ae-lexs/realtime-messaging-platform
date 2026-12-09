---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#80
created: 2026-12-09
---

# Work item 80: review against the ticket

**Spec source:** issue #80 (spec of 2026-12-06, decisions D1-D4; review attempt 1 F1 decision of 2026-12-08, [comment](https://github.com/ae-lexs/realtime-messaging-platform/issues/80#issuecomment-7539827325)). **Diff:** PR #127, `main...32ce355` (merge base `6ff148e`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-09. Context given: spec, context packet, whole PR diff, PR body, review attempt 1, the owner's F1 decision, lenses. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes: all seven, plus References and Changelog |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: D1-D4 cited to the decisions comment on #80; the attempt 1 F1 question was answered by Alexis on 2026-12-08 (remove the rule, renumber nothing, keep the mappings) |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: item 1 (pre-merge), item 2 (test env, none), D (`docs/ERROR_CATALOGUE.md` L38-L41, L53) |

**Grade:** usable as is. Context E2 and D1 still state the "4000 + (HTTP status - 400)" generalisation that attempt 1 found false. The decision stands without it, because the four new codes are right on their own terms, and the owner's decision scopes the fix to the diff. The issue-side text is N3.

## Diff stat

`git diff --stat main...32ce355`: 4 files, +149 / -5.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Mapper | `internal/errmap/websocket.go` (+9) | yes |
| Test | `internal/errmap/websocket_test.go` (+7) | yes |
| Document | `docs/ERROR_CATALOGUE.md` (+6 / -5) | yes |
| Work item | `docs/work/80/review.md` (+127, review attempt 1; this file replaces it) | yes |

Commits: `f3d9873` (red), `5fa329e` (green), `6f711d1` (review attempt 1), `fedff54` (merge of `main` into the branch), `32ce355` (F1 fix). The branch is based on `main`, with no stacking. GitHub reports the PR as `MERGEABLE`.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `f3d9873` (test only: `websocket_test.go` +7) | Reproduced on a scratch copy of `32ce355`, with `websocket.go` and the catalogue put back to `8ee9e14`: `go test ./internal/errmap/` fails exactly `TestToWebSocketClose/ErrInvalidOperation`, `/ErrChatFull`, `/ErrAlreadyMember`, `/ErrIdempotencyKeyReused` | yes: `5fa329e` is its only child |

Green: `go test -race -count=1 ./internal/errmap/` on a scratch copy of `32ce355` (golang:1.26-bookworm) gives `ok`. The four rows pass in `TestToWebSocketClose` and in `TestErrorCatalogueMatchesErrmap`.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| `ErrInvalidOperation` → 4000 `invalid_operation` | `internal/errmap/websocket.go:68`; `websocket_test.go:47`; catalogue L38 | holds |
| `ErrChatFull` → 4000 `chat_full` | `websocket.go:69`; test `:48`; catalogue L39 | holds |
| `ErrAlreadyMember` → 4009 `already_a_member` | `websocket.go:70`; test `:49`; catalogue L40 | holds |
| `ErrIdempotencyKeyReused` → 4009 `idempotency_key_reused` | `websocket.go:71`; test `:50`; catalogue L41 | holds |
| D2: the reasons are the REST codes in snake case | catalogue REST-code column L38-L41 (`INVALID_OPERATION`, `CHAT_FULL`, `ALREADY_A_MEMBER`, `IDEMPOTENCY_KEY_REUSED`) | holds |
| No new close-code constant | `websocket.go:22-30` unchanged against `main` | holds |
| F1 decision: the rule is removed from the catalogue note | `32ce355` deletes "the codes follow the others, 4000 + (HTTP status - 400)" from `docs/ERROR_CATALOGUE.md:53` | holds |
| F1 decision: the rule is removed from the `websocket.go` comment | `32ce355`, `websocket.go:64-67` | holds |
| F1 decision: the rule is removed from the `websocket_test.go` comment | `32ce355`, `websocket_test.go:45-46` | holds |
| F1 decision: no existing row renumbered | `git diff main...32ce355 -- internal/errmap/websocket.go` adds lines only; the catalogue diff touches only rows L38-L41, the note and the changelog | holds |
| F1 decision: mappings kept | `git diff 5fa329e 32ce355` on `websocket.go` and `websocket_test.go` changes comment lines only; no mapping row and no test row | holds |
| Nothing else in the diff states the rule as a rule | `grep -rn "HTTP status - 400\|4000 +"` over `docs/` and `internal/` on the head finds it only in `docs/work/80/review.md`, where attempt 1 quotes it as a false claim (this file replaces that one). PR body: *What* says 4000 for the two HTTP 400 errors and 4009 for the two HTTP 409 errors, "as most rows pair them", and names both exceptions (4013, 4009); *How Tested* mentions the rule only to describe F1. Both are accurate. | holds |
| E1 / D3: no caller of `ToWebSocketClose` outside `errmap` | unchanged by the attempt 2 commits, which touch comments and a note only (attempt 1 checked it on `5fa329e`) | holds |

### Do the tests prove each row?

Mutants run on a scratch copy of `32ce355` (`go test ./internal/errmap/`):

| Mutant | `TestToWebSocketClose` | `TestErrorCatalogueMatchesErrmap` |
|---|---|---|
| `ErrChatFull` code 4000 → 4009 | FAIL | FAIL |
| `ErrIdempotencyKeyReused` row deleted (falls back to 1011) | FAIL | FAIL |
| catalogue only: `ErrAlreadyMember` reason → `already_member` | pass | FAIL |
| none (restored) | pass | pass |

Every code and reason of the four rows is pinned by the unit test and by the catalogue test.

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Four mappings, red then green; required checks green | red `f3d9873` and green on `32ce355` reproduced on a scratch copy; `gh pr checks 127`: all 22 checks pass on `32ce355`, including Unit Tests, Go Lint, claims-check and pr-body-check ([checks](https://github.com/ae-lexs/realtime-messaging-platform/pull/127/checks)) | yes |
| 2 | No test-env or production item | E1 unchanged | n/a |
| D | Documents: `docs/ERROR_CATALOGUE.md` rows L38-L41 and the note at L53 | the rows match `websocket.go:68-71`, which the catalogue test proves; the note at L53 now says only that the mappings exist, that no WebSocket path raises these errors yet, and that the reasons are the REST codes in snake case, all true; changelog row L76 is correct | yes |

## Documents

- **`docs/ERROR_CATALOGUE.md`:** rows L38-L41 agree with the code. The note at L53 no longer states a numbering rule. Nothing in the table contradicts the note.
- **ADR-005 §1.2:** lists only setup close codes 1008, 1011, 1013. It is not affected; the 1013-vs-4029 discrepancy noted in attempt 1 predates this PR.
- **ADR-006:** scopes the four errors to REST. Nothing disagrees.

## Public artifacts

PR body, as now on #127: no local or private filesystem paths, no wiki-links, no private note or tool names. It links only to github.com: the head SHA, the red, green and fix commits, the checks page, #73, #80 and two #80 comments. Every link returns HTTP 200, and the GitHub API confirms both comment IDs belong to #80. N2 from attempt 1 (*Why* linked #80 for #73) is fixed: *Why* now links #73.

## ADR amendments

None in the diff, and none needed (no ADR lists application close codes). The `adr-amendment` check passes.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | the diff compares ints and strings only |
| L2 A PR claim without a link to its source | no | each claim in the body has a link or a counted `(no link: a local run ...)`. The codes claim links the decisions comment, which still states the rule (N3), but the body's own sentence is accurate |

Known failure classes K1-K5 (fail closed, `MAKEFLAGS`, failed-step stop, check after the artifact exists, `$()` through make): none applies to a Go mapping table and its tests.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 (attempt 1) | important, **closed** | The "4000 + (HTTP status - 400)" rule is gone from the catalogue note and both code comments, no row is renumbered, and the mappings are unchanged and tested. | `32ce355`; the claims and mutants above | closed |
| N1 | nice-to-have (carried from attempt 1, still open) | `TestWebSocketMappingCompleteness` ("every domain error has an explicit mapping") still leaves out the four newly mapped errors. The catalogue test covers them, so the gap is redundancy only. | `internal/errmap/websocket_test.go:135-164` | Add `ErrInvalidOperation`, `ErrChatFull`, `ErrAlreadyMember` and `ErrIdempotencyKeyReused` to its list. |
| N3 | nice-to-have | The rule survives outside the diff as a stated fact in two places: the spec decisions comment, D1 option a ("every application code is 4000 + (HTTP status - 400) of the errors it carries"), which the PR body cites for the codes, and spec context E2 / D1 ("by the 4000 + (HTTP status - 400) convention"). The owner's decision scoped the fix to the catalogue and the code, so this does not block. | [#80 comment 7463455377](https://github.com/ae-lexs/realtime-messaging-platform/issues/80#issuecomment-7463455377), row D1; spec Context table and D1 | Add a one-line correction on #80 (or in the spec changelog) pointing to the F1 decision, so a reader who follows the PR link is not misled. |

No critical or important findings open.

## Raise the bar (not blocking)

- ADR-005 §1.2 says the gateway closes with `1013` when rate limited, while `ErrRateLimited` maps to `4029`. This predates the PR and deserves a ticket, carried from attempt 1.
- If a future WebSocket path raises `chat_full` or `already_a_member`, an `error` frame (ADR-005) may suit a per-request refusal better than closing the connection. That ticket should decide, not inherit the close mapping by default.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [x] Head still green after this commit: all 22 checks pass on `32ce355` ([checks](https://github.com/ae-lexs/realtime-messaging-platform/pull/127/checks)); re-check after this file is committed

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #127 against #80: FAIL (F1). |
| 2026-12-09 | Review attempt 2 of PR #127 against #80, head `32ce355`: F1 closed; N1 carried, N3 added; PASS. |

**Verdict: PASS**
