---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#82
created: 2026-12-05
---

# Work item 82: review against the ticket

<!--
Review template v0.2. Lives at docs/work/82/review.md and is committed to the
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

**Spec source:** issue #82 ([decisions](https://github.com/ae-lexs/realtime-messaging-platform/issues/82#issuecomment-7432346636)). **Diff:** PR #93, `main...841ffe6`.
**Reviewer:** fresh-context subagent, 2026-12-05, given the spec, the recorded decisions, the diff, the PR body and the review lenses only. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present | yes |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: D1-D4 and the appetite cite Alexis's answers of 2026-12-05 |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes |

**Grade:** usable as is. The script's argument changed from `TITLE` to `TITLE_FILE` (N6), and the spec now says so.

## Diff stat

| Area | Files | Inside the predicted set? |
|---|---|---|
| `.github/workflows/pr-title.yaml` | 1 (new) | yes (P5: a new workflow) |
| `scripts/pr-title-check.sh`, `scripts/pr_title_check.py`, `scripts/tests/pr-title-check.test.sh`, `scripts/tests/fixtures/pr-title/pr-titles-1-91.tsv` | 4 (new) | yes |
| `Makefile`, `CONTRIBUTING.md` | 2 | yes |
| `docs/work/82/review.md` (this file) | 1 | review artifact |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| e19d61e | 0 passed, 23 failed (checker absent) | yes, before 841ffe6 (23/23) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| `ci` in Types, `chore` narrowed, closed Scopes table; the "broader scopes" line removed | `CONTRIBUTING.md` §Commit Conventions | holds |
| Types and scopes read from CONTRIBUTING; form, known type and scope, non-empty description; allowed lists printed on failure; exit 2 fail-closed | `scripts/pr_title_check.py` `table()`, `FORM`, `main()` | holds |
| `make pr-title-check` with `TITLE=`, `TITLE_FILE=` or `PR=` | `Makefile` | holds (N1, N2) |
| Job `pr-title-check` on opened, edited, synchronize, reopened; title via `env:` to a file | `.github/workflows/pr-title.yaml` | holds |
| Tests in `make script-test` and the job | `Makefile`, workflow | holds |
| Past 49 titles: exactly #7 #11 #12 #13 #14 #17 #19 #20 #21 #39 #49 #68 #69 fail | test replay, reproduced by the reviewer | holds |
| D1 as applied: the 12 kept scopes are all in the table; the 7 dropped ones are all absent; Alexis's named areas are all present; the PR body's dropped list matches the decision comment | `CONTRIBUTING.md` Scopes table; PR body | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Types and Scopes tables | `CONTRIBUTING.md` | yes |
| 2 | Check and tests | 23/23; [pr-title-check run 47482283210](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47482283210) | yes |
| 3 | Job on title edits; negative control | pass, then fail with `unknown type 'feature'` [47482522053](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47482522053), then pass on restore [47482624617](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47482624617) | yes |
| D | Documents: CONTRIBUTING.md; #82 issue body | diff; issue body carries the decisions | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | Make expands `$` in `TITLE=`; CONTRIBUTING suggests `TITLE='…'` without a warning | probe: `$5` lost, `$(shell …)` ran | open; CI passes `TITLE_FILE`, PR Trade-offs say so |
| N2 | nice-to-have | An inherited `TITLE` environment variable wins over `PR=` | recipe order | open |
| N3 | nice-to-have | PR body listed `scripts` as newly added; it was already in use (#54) | PR body | fixed in the PR body |
| N4 | nice-to-have | Parser takes the first `### Types` / `### Scopes` anywhere; a `#` line in a fence or a blank line in a table cuts it short | probes; all fail closed | open; scope the search to `## Commit Conventions` |
| N5 | nice-to-have | Invisible description (zero-width space) passes; an uncaught exception exits 1, not 2 | probes | open |
| N6 | nice-to-have | Spec said `pr-title-check.sh TITLE`; the wrapper takes `TITLE_FILE` | spec vs diff | fixed in the spec |

**Result:** no open critical or important findings. 4 nice-to-haves open (N1, N2, N4, N5).

## Raise the bar

- Reject `chore(ci)` now that `ci` is a type, if one spelling is wanted.
- Test a rules file with Types but no Scopes, and the reverse.
- The squash-title setting the check relies on (`squash_merge_commit_title: PR_TITLE`) is in context E2. Verify reads it back.

## Changelog

| Date | Change |
|---|---|
| 2026-12-05 | Review attempt <n> of PR #<n> against #82. |
