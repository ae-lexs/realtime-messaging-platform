---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#80
created: 2026-12-06
---
# Work item 80: review against the ticket

**Spec source:** issue #80 (spec of 2026-12-06, decisions D1-D4). **Diff:** PR #127, `main...5fa329e` (base `8ee9e14`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, context packet, diff, PR body, lenses. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes: all seven, plus References and Changelog |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: D1-D4 cited to the decisions comment on #80 (agent-decided under Alexis's queue rule); none open |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: item 1 (pre-merge), item 2 (test env, none), D (`docs/ERROR_CATALOGUE.md` L38-L41, L53) |

**Grade:** usable with the gap below. Context E2, which D1 cites, states that "each [application code] is 4000 + (HTTP status - 400) of the errors it carries". That is not true of every existing row (see F1). D1 itself still holds: the four new rows do satisfy the formula, so the decision is sound; only the generalisation is wrong, and it was copied into the code, the catalogue and the PR body.

## Diff stat

`git diff --stat 8ee9e14...5fa329e`: 3 files, +22 / -5.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Mapper | `internal/errmap/websocket.go` (+9) | yes |
| Test | `internal/errmap/websocket_test.go` (+7) | yes |
| Document | `docs/ERROR_CATALOGUE.md` (+6 / -5) | yes |
| Work item | `docs/work/80/` | not yet on the head; the PR body says it is committed before merge |

Branch is based on `main` (`8ee9e14` is an ancestor of `5fa329e`); two commits, no stacking.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `f3d9873` (test only: `websocket_test.go` +7) | Reproduced by this reviewer: `go test ./internal/errmap/` with `websocket.go` and the catalogue at `f3d9873` fails exactly `TestToWebSocketClose/ErrInvalidOperation`, `/ErrChatFull`, `/ErrAlreadyMember`, `/ErrIdempotencyKeyReused` | yes: `5fa329e` is its only child |

Green: `go test -race ./internal/errmap/` on `5fa329e` in the toolbox: `ok`.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| `ErrInvalidOperation` → 4000 `invalid_operation` | `internal/errmap/websocket.go:68`; test `websocket_test.go:47`; catalogue L38 | holds |
| `ErrChatFull` → 4000 `chat_full` | `websocket.go:69`; test `:48`; catalogue L39 | holds |
| `ErrAlreadyMember` → 4009 `already_a_member` | `websocket.go:70`; test `:49`; catalogue L40 | holds |
| `ErrIdempotencyKeyReused` → 4009 `idempotency_key_reused` | `websocket.go:71`; test `:50`; catalogue L41 | holds |
| D2: reasons are the REST codes in snake case | `http.go:64-69` (`INVALID_OPERATION`, `CHAT_FULL`, `ALREADY_A_MEMBER`, `IDEMPOTENCY_KEY_REUSED`) | holds |
| No new close-code constant | `websocket.go:22-30` unchanged | holds |
| First-match ordering does not shadow the new rows | the four are distinct sentinels from `errors.New` (`internal/domain/errors.go:32-39`), none wraps `ErrAlreadyExists` or `ErrInvalidInput`, so the earlier rows at `websocket.go:46-62` cannot catch them | holds |
| E1 / D3: no caller of `ToWebSocketClose` outside `errmap` | `git grep ToWebSocketClose` on the head: only `internal/errmap/` (code, two tests) and `docs/tbd/PR0-DECISIONS.md` (design sketch). No `errmap.Close*` constant or literal 4xxx code is used outside `internal/errmap/` in `internal/` or `cmd/` | holds |
| E2: every application code is 4000 + (HTTP status - 400) of the errors it carries | false for two existing rows: `ErrMessageTooLarge` is HTTP 400 (`http.go:55`) but closes 4013 (`websocket.go:78`, catalogue L33); `ErrDuplicateMessage` is HTTP 200 (`http.go:37`) but closes 4009 (`websocket.go:62`, catalogue L21). Holds for every other row | does not hold (F1) |

### Do the tests prove each row?

Mutants run on a scratch copy of the head (`go test ./internal/errmap/`):

| Mutant | `TestToWebSocketClose` | `TestErrorCatalogueMatchesErrmap` |
|---|---|---|
| `ErrChatFull` code 4000 → 4009 | FAIL | FAIL |
| reasons of `ErrAlreadyMember` and `ErrIdempotencyKeyReused` swapped | FAIL | FAIL |
| `ErrInvalidOperation` row deleted (falls back to 1011) | FAIL | FAIL |
| `ErrIdempotencyKeyReused` code → 4022 | FAIL | FAIL |
| catalogue only: `ErrChatFull` WebSocket close 4000 → 4009 | pass | FAIL |
| catalogue only: `ErrAlreadyMember` reason → `already_member` | pass | FAIL |

Every code and every reason of the four rows is pinned twice. The catalogue test reads the WebSocket columns: `catalogue_test.go:163,172-173` builds them from `errmap.ToWebSocketClose`, `:210-211` parses columns 5 and 6, and `:144` compares the whole row.

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Four mappings, red then green; required checks green | red `f3d9873` and green `5fa329e` reproduced locally; CI not watched by this review | yes (local); CI per the PR's checks page |
| 2 | No test-env or production item | E1 confirmed | n/a |
| D | Documents: `docs/ERROR_CATALOGUE.md` rows L38-L41 and the note at L53 | rows updated and held to the code by the catalogue test; note at L53 replaced, but its new sentence states the false convention (F1); changelog row added (L76) | partly (F1) |

## Documents

- **`docs/ERROR_CATALOGUE.md`:** rows L38-L41 match `websocket.go:68-71` (proved by the catalogue test). The new note at L53 says "the codes follow the others, 4000 + (HTTP status - 400)", which the same table contradicts at L21 and L33 (F1). The changelog row at L76 is correct.
- **ADR-005 §1.2 (L260-L266):** lists only setup close codes 1008, 1011, 1013. No 4xxx code is listed, so nothing disagrees with this change.
- **`docs/CLIENT_PROTOCOL_CONTRACT.md`:** lists no close codes (only RS-03 names the `slow_consumer` close reason); nothing disagrees.
- **ADR-006 (§4 tables at L1175-L1339, §10.2 at L301, L2053):** defines the four errors on REST only and says nothing about WebSocket; nothing disagrees.
- **`docs/tbd/PR0-DECISIONS.md` L365-L380:** an older design sketch of the WebSocket table, without the four errors; it never listed them, so no new disagreement (it is a TBD document, not a source of record).

## Public artifacts

PR body: no local or private filesystem paths (only repo-relative paths such as `docs/work/80/`), no wiki-links. Links are to the head SHA, the red and green commits, the checks page and the #80 decisions comment. It repeats the false convention in the first bullet of *What* (F1).

## ADR amendments

None in the diff, and none needed: no ADR lists application close codes (ADR-005 §1.2 lists only 1008/1011/1013, unaffected), and ADR-006 scopes these errors to REST. The spec's "no ADR change" holds.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | the diff compares ints and strings only (`websocket_test.go:78-79`) |
| L2 A PR claim without a link to its source | minor, not blocking | *Why*: "The gap was found by the error catalogue of #73" links #80 rather than #73 (N2). The convention claim is linked to the decisions comment, but the claim is false (F1) |

Known failure classes K1-K5 (fail closed, `MAKEFLAGS`, failed-step stop, check after the artifact exists, `$()` through make): none applies to a Go mapping table and its tests; no repeat.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | The diff states as a rule that application close codes are "4000 + (HTTP status - 400)" of the errors they carry ("the codes follow the others"). Two existing rows break it: `ErrMessageTooLarge` (HTTP 400, close 4013) and `ErrDuplicateMessage` (HTTP 200, close 4009). The false claim is in the catalogue, the document of record that other documents defer to, as well as in a code comment, a test comment and the PR body. The four new codes themselves are correct. | `docs/ERROR_CATALOGUE.md:53` vs `:21`, `:33`; `internal/errmap/websocket.go:66-67` vs `:62`, `:78`; `internal/errmap/http.go:37`, `:55`; `internal/errmap/websocket_test.go:45`; PR body *What*, bullet 1; spec context E2 | Fix the wording in all four places. Either say the four new codes follow the HTTP status of each error (400 → 4000, 409 → 4009), as most rows do, or keep the general rule and name its two exceptions (4013 for message size, whose HTTP status is 400; 4009 for the deduplication signal, whose HTTP status is 200). |
| N1 | nice-to-have | `TestWebSocketMappingCompleteness` ("every domain error has an explicit mapping") still leaves out the four errors. That was correct while they had no mapping. Now they do, so the list should include them. The catalogue test already covers the gap. | `internal/errmap/websocket_test.go:135-164` | Add the four errors to the list. |
| N2 | nice-to-have | The PR body's *Why* says the gap "was found by the error catalogue of #73" but links #80. | PR body, *Why* | Link #73. |

**Verdict basis:** one important finding (F1).

## Raise the bar (not blocking)

- ADR-005 §1.2 (L266) says the gateway closes with `1013` when rate limited, while `ErrRateLimited` maps to `4029` (`websocket.go:82`, catalogue L42). This predates the PR. It is worth a ticket so the ADR points to the catalogue for post-upgrade closes.
- D3 adds close codes for per-request refusals (`chat_full`, `already_a_member`). If a future WebSocket path raises these errors, an error frame (ADR-005's `error` message) is likely more fitting than closing the whole connection. That ticket should decide close vs error frame, not inherit the close mapping by default.
- A small test could pin the convention: for each catalogue row with a 4xxx close, assert `code == 4000 + (status - 400)` unless the row is on an explicit exceptions list. F1's kind of drift would then fail a test, not need a reviewer to spot it.

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #127 against #80. |

**Verdict: FAIL**
