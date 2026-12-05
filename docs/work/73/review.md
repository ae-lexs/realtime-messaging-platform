---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#73
created: "2026-12-05"
---

# Work item 73: review against the ticket

**Spec source:** issue #73, which is section T1 of #44's approved spec (Tickets → T1). **Diff:** PR #79, `main...09a3513` (base `d4266a8`). The delta since attempt 1 is `6426915..09a3513`.
**Reviewer:** fresh-context subagent, 2026-12-05. Context given: the spec, the diff and attempt 1's findings (plus the lenses and this template). It also saw the delta, the commit list and `red-2.log`. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present | Yes. T1 selects from the parent: Proposed solution row T1, Test plan `TestErrorCatalogueMatchesErrmap`, Measurement 1, DoD 1, and row D's `docs/ERROR_CATALOGUE.md`. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. D2 b and D3 a are answered; D4–D7 were answered 2026-12-05. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. |

**Grade:** usable, with one gap. "Client action" appears only in row T1, nothing defines it, and the test plan doesn't check it. That gap is F2, now closed by Alexis's decision (2026-12-05): the client action is the `Retry` column, recorded on #44's spec, Tickets → T1.

## Diff stat

| Area | Files | Inside the predicted set? |
|---|---|---|
| docs | `docs/ERROR_CATALOGUE.md` (new) | yes |
| test | `internal/errmap/catalogue_test.go` (new) | yes |

There is no runtime change.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `4a49824` | `red-1.log`: the catalogue is absent | yes, before `6426915` |
| `09a3513` (F1 fix) | `red-2.log`: a mutation moves `ErrNotFound`'s row into the unmapped table. The control run at `6426915` passes (the hole). With the fix, `unmapped/ErrNotFound` fails | yes; both runs use the same mutation |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| Columns: gRPC, HTTP, REST code, WebSocket close and reason | catalogue: 29 domain rows plus the fallback row | holds |
| Client action column | the `Retry` column (from `domain.IsRetryable`), which is the client action by Alexis's decision | holds (F2 closed by decision) |
| It fails on any disagreement with the three mappers | `mappedRow`; whole-row `assert.Equal` | holds |
| It fails on a domain error with no entry | AST scan plus `ElementsMatch`; exactly one entry each | holds |
| Every domain error is checked against the mappers | 29 rows; the 2 unmapped errors are checked to map as the fallback row | holds (F1 resolved) |
| No runtime change | only `_test.go` and `.md` files | holds |

The F1 fix was searched for holes: a missing fallback row, an unknown unmapped name, and loop-variable capture. None gives a false pass. One residual case: an error explicitly mapped to exactly the fallback values would pass in the unmapped table, but its behaviour is the fallback's, so the doc stays true.

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | The catalogue exists, with its test green | CI 14/14 green on `09a3513` | yes |
| M1 | PASS, one subtest per domain error | 29 row subtests, 2 `unmapped/*` subtests, the fallback row and 2 structural subtests | yes |
| D | `docs/ERROR_CATALOGUE.md` | new, with References and Changelog; it states the unmapped rule; no local path or wiki-link | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | both `assert.Equal` calls compare `catalogueRow`, a struct of strings |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | **Resolved.** Errors in the unmapped table are now checked against the fallback row | `catalogue_test.go` (unmapped subtests); `red-2.log` | closed in `09a3513` |
| F2 | important | **Closed by decision (Alexis, 2026-12-05: a).** `Retry` is the client action; recorded on #44's spec (Tickets → T1); no code change. Original finding: the spec's "client action" column was replaced by `Retry`, and the change isn't recorded. Spec rev 2 doesn't define "client action", so this is Alexis's decision, not a defect the executor can fix. It matters for T3 (#75): per-error client guidance in the ADRs would have no column to go to | catalogue intro and header; spec row T1; [decision table](https://github.com/ae-lexs/realtime-messaging-platform/issues/73#issuecomment-7430662180) | closed by decision, no code change |
| N1 | nice-to-have | The AST scan reads only `internal/domain/errors.go` | `catalogue_test.go` | Parse every non-test file in `internal/domain` |
| N2 | nice-to-have | The separator row isn't checked, and a `\|` inside a cell would split it | `tableRows`, `splitRow` | Assert the separator's shape |
| N3 | nice-to-have | **Resolved** by `red-2.log` | | closed |
| N4 | nice-to-have | The red logs aren't in the PR | | Commit them if the repo keeps red logs |

## Raise the bar (not blocking)

- Generate the table from the mappers (`go generate` plus a golden check).
- A follow-up issue for the four chat-management errors that close WebSocket with `1011 internal_error`.
- Namespaced subtest names (`row/ErrNotFound`, `row/fallback`).

## Verdict

**Approved for merge, pending a green head.** 0 critical; 0 important open (F1 resolved in `09a3513`; F2 closed by Alexis's decision a, no code change); 3 nice-to-have open (N1, N2, N4), kept as nice-to-haves. Alexis merges.

## Changelog

| Date | Change |
|---|---|
| 2026-12-05 | Review attempt 1 (in `review-1.md` with the work item): F1, F2 important; N1–N4. |
| 2026-12-05 | Review attempt 2: F1 and N3 resolved; F2 open for Alexis; N1, N2, N4 carried. |
| 2026-12-05 | F2 closed by Alexis's decision (a: `Retry` is the client action), recorded on #44's spec; no code change. N1, N2, N4 stay nice-to-haves. Verdict: approved for merge. |
