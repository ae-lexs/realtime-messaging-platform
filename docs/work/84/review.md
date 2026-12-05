---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#84
created: 2026-12-05
---

# Work item 84: review against the ticket

<!--
Review template v0.2. Lives at docs/work/84/review.md and is committed to the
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

**Spec source:** issue #84 ([decisions](https://github.com/ae-lexs/realtime-messaging-platform/issues/84#issuecomment-7431643482)). **Diff:** PR #91, `main...ffebff7`.
**Reviewer:** two fresh-context subagents, 2026-12-05, each given the spec, the diff and the review lenses; attempt 2 also had attempt 1's findings. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: D1-D4 and the appetite cite Alexis's answers of 2026-12-05 |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes |

**Grade:** usable as is

## Diff stat

| Area | Files | Inside the predicted set? |
|---|---|---|
| `.github/pull_request_template.md`, `.github/workflows/pr-body.yaml` | 2 | yes |
| `scripts/pr-body-check.sh`, `scripts/pr_body_check.py`, `scripts/tests/pr-body-check.test.sh`, 16 fixtures | 19 | yes |
| `Makefile`, `CONTRIBUTING.md` | 2 | yes |
| `docs/work/84/review.md` (this file) | 1 | review artifact |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| c7c77fe | 0 passed, 20 failed (checker absent) | yes, before ad08f92 (20/20) |
| e799b9e | 22 passed, 7 failed (review attempt 1 cases) | yes, before ffebff7 (29/29) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| Template with five headings, comment prompts | `.github/pull_request_template.md` | holds |
| Headings read from the template; missing or out-of-order heading fails | `scripts/pr_body_check.py` `main()` | holds |
| Unlinked claim item fails; escapes counted (D1) | `has_link`, `ESCAPE`, `CLAIM_SECTIONS` | holds |
| Empty or comment-only section fails (D2) | `strip_comments`, empty-section check | holds |
| `make pr-body-check BODY=` / `PR=` | `Makefile` | holds |
| Job `pr-body-check` on opened, edited, synchronize, reopened; body passed through `env:` | `.github/workflows/pr-body.yaml` | holds |
| Tests in `make script-test` | `Makefile`, `scripts/tests/pr-body-check.test.sh` | holds (29 cases) |
| CONTRIBUTING pointer, link rule, D3 exception | `CONTRIBUTING.md` §PR Description Template | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Template exists | `.github/pull_request_template.md` | yes |
| 2 | Check and tests | 29/29 locally; [pr-body-check run 47478665601](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47478665601) | yes |
| 3 | Job runs on body edits; negative control | pass [47477668476](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47477668476), fail on a body without Trade-offs [47477891125](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47477891125), pass on restore [47478131302](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47478131302) | yes |
| D | Documents: CONTRIBUTING.md; issue #84 body | diff; issue body carries the scope and decisions | yes, and CONTRIBUTING matches the code (attempt 2) |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| I1 | important | Spec test row "the filled template passes" had no test | attempt 1 | fixed in e799b9e |
| I2 | important | A bare URL after `(` was not a link | attempt 1 probe | fixed in ffebff7 |
| I3 | important | CONTRIBUTING said "a markdown link"; code accepted only http(s) | attempt 1 probes | fixed in ffebff7 (code and doc) |
| N1-N3, N9 | nice-to-have | SHA after `@`, escape case and parentheses, encodings, help line | attempt 1 | fixed in ffebff7 |
| N4 | nice-to-have | Parser isn't CommonMark (unclosed comment, indented heading, indented code) | attempt 1 probes | open |
| N5 | nice-to-have | make collapses exit 1 and 2 | attempt 1 probe | open |
| N6 | nice-to-have | `branches: [main]` beyond "every PR" | `pr-body.yaml` | open; every PR targets main |
| N7 | nice-to-have | Most failure cases grep generic phrases | test script | partly fixed (line assertion on the unlinked case) |
| A1 | nice-to-have | Greedy escape: text may follow the escape if the item ends in `)` | attempt 2 probe | open; still counted as an escape |
| A2 | nice-to-have | Any inline target counts, e.g. `[spec](TODO)` | attempt 2 probe | open; D1 says "markdown link" |
| A3 | nice-to-have | Any `@hex` with a digit and a letter counts | attempt 2 probe | open |
| A4 | nice-to-have | CONTRIBUTING says `https://`; code also accepts `http://` | attempt 2 probe | open |

**Result:** no open critical or important findings.

## Raise the bar

- Accept every form GitHub autolinks and reject placeholder targets such as `TODO`.
- Fail on an unclosed `<!--`, which hides the rest of the body on GitHub.
- Check that the four Rollout items (definition of done, measurement plan, flag, rollback criteria) are present.

## Changelog

| Date | Change |
|---|---|
| 2026-12-05 | Review attempt <n> of PR #<n> against #84. |
