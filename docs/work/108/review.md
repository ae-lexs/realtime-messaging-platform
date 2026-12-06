---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#108
created: 2026-12-06
---

# Work item #108: review against the ticket

**Spec source:** issue [#108](https://github.com/ae-lexs/realtime-messaging-platform/issues/108) and its spec `docs/work/108/spec.md` (spec template v0.1), with context packet `docs/work/108/context.md`. **Diff:** PR [#121](https://github.com/ae-lexs/realtime-messaging-platform/pull/121), `d45a7fd...b48debf`.
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, context packet, issue with comments, diff, PR title/body/checks, factory review standards; nothing else. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, all seven, plus rollback criteria and changelog. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. The rewording is cited to issue #108 (orchestrator under Alexis's delegation); "no red commit" and appetite are cited to [issuecomment-7453226662](https://github.com/ae-lexs/realtime-messaging-platform/issues/108#issuecomment-7453226662). None left open. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. One item, D (Documents), tagged pre-merge, artifact `docs/standards/GO.md`. |

**Grade:** usable as is. Small note: the spec's "Reword like GO.md:265" follows the issue, which cites GO.md at `9a7e94c`; at `d45a7fd` the context-propagation paragraph is GO.md:267 (line 265 is error handling). The commit message cites :267 correctly.

## Diff stat

`git diff --stat d45a7fd...b48debf`: `docs/standards/GO.md | 2 +-`, one commit (`b48debf`).

| Area | Files | Inside the predicted set? |
|---|---|---|
| Standards doc | `docs/standards/GO.md` (1 line changed, line 189) | yes (context packet Pn: GO.md only) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none | No red commit, by recorded decision: wording only, and no check fails on the old row (context E2: the old row names the `Go Lint` job, so `claims-check` passes it). Decision: [issuecomment-7453226662](https://github.com/ae-lexs/realtime-messaging-platform/issues/108#issuecomment-7453226662), option (a): "the review is the proof". | n/a |

The reason holds: the claims check only tests that an enforcement line names a job that runs, and the old row did, so no automated check could go red on its wording.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| The row says what contextcheck checks: a context not inherited from the caller, breaking the call chain | `docs/standards/GO.md:189` at `b48debf`; matches `.golangci.yml:26` ("Non-inherited context breaks the call chain"), GO.md:115, GO.md:267 and GO.md:283; matches the upstream README (https://github.com/kkHAIKE/contextcheck): "check whether a function uses a non-inherited context that could result in a broken call link" | holds |
| The row names the job that runs it | `Go Lint` is a required check on this PR and passed ([job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47619796328/job/145988065934)) | holds |
| The rest (choosing a context over done channels) is Review-enforced | GO.md:189 "Choosing a context over done channels is Review-enforced (#108)". Upstream README describes only context passing/deriving/replacing; it does not mention channel-based cancellation, so no linter in `.golangci.yml` covers the anti-pattern. Wording uses GO.md's defined level "Review-enforced" (GO.md:240) and mirrors GO.md:267's "Partly CI-enforced ... review-enforced" split | holds |
| P1: claims check still passes | `scripts/claims-check.sh` run in the checkout at `b48debf`: `claims-check: 23 claim(s), 0 failing`, exit 0. Down from 24 at `d45a7fd` (E2) because the row now contains "Review-enforced" and is exempt (`scripts/claims_check.py:203`). CI [`claims-check`](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47619796559/job/145988065808) passed | holds |
| Pn: only GO.md changes | diff stat above | holds |
| Table still renders | Line 189 splits into 5 `\|`-fields like every row of the table (lines 185-192); 6 backticks (balanced); no `\|` inside the cell | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| D | Documents: GO.md:189 says what contextcheck checks and that the rest is Review-enforced | `docs/standards/GO.md:189` at `b48debf`; consistent with `.golangci.yml:26` and GO.md:115/267/283 | yes |

Measurement plan #1 (claims check failing claims: expected 0): observed 0 locally and in CI.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | no (one weak link, N2) | Every checkable sentence in the PR body links a commit, file at a commit, issue, decision comment, or carries `(no link: ...)`. The Trade-offs sentence links a decision comment that does not itself state the exemption rule (N2). |

## Known failure classes (K1-K5)

| Class | Applies? | Result |
|---|---|---|
| K1 fail closed | no | docs-only diff, no input handling |
| K2 `MAKEFLAGS` | no | no make invocation changed |
| K3 failed step stops what follows | no | no script sequence changed |
| K4 check after the thing exists | no | no check placement changed |
| K5 `$()` in make values | no | no Makefile change |

## Public-artifact check

`scripts/public-artifact-check.sh` (ai-software-factory) on the PR #121 body and the issue #108 comment, with the private-name deny file set: `clean (2 input(s), 17 patterns)`, exit 0. No wiki-links, vault paths or local paths.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | PR body's GO.md link uses anchor `#concurrency-patterns`, which no heading in GO.md produces; the link opens the file at the top, not the row. `#when-to-use-what` or `#L189` would land on it. | PR #121 body, What section; GO.md headings at `b48debf` (`### Concurrency` line 119, `### When to Use What` line 183) | open, not blocking |
| N2 | nice-to-have | Trade-offs bullet ("a line with Review-enforced is exempt from the claims check") links the decision comment, which doesn't state that rule. The rule's source is GO.md:242 / `scripts/claims_check.py` (D3 (a), line 26 and line 203). | [issuecomment-7453226662](https://github.com/ae-lexs/realtime-messaging-platform/issues/108#issuecomment-7453226662); `scripts/claims_check.py:26` at `b48debf` | open, not blocking |
| N3 | nice-to-have | Commit subject `docs(standards): ...` uses scope `standards`, which is not in the PR-title scope table (the PR was retitled to `docs: ...` and passes [`pr-title-check`](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47619963259/job/145988588148)). Harmless on a squash merge as long as the squash subject is the PR title. | `git log -1 b48debf`; `scripts/pr_title_check.py` | open, not blocking |

No critical or important findings.

## Raise the bar (not blocking)

- contextcheck also reports a callee that should take the caller's context ("Function `call3` should pass the context parameter", upstream README). The row's "reports a context that isn't inherited from the caller" covers it in spirit; if GO.md:115/283 ever get reworded, one shared phrase for all four mentions would stop them drifting.
- GO.md:267 writes "review-enforced" lowercase while the defined level (GO.md:240) and line 189 use "Review-enforced"; the claims check is case-insensitive, so this is cosmetic only.

## Gate

- [ ] `review.md` committed on the PR head (left to the orchestrator; this reviewer is read-only)
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (`docs/standards/GO.md:189` vs `.golangci.yml:26`)
- [x] Head green at `b48debf`: all 22 checks pass, including [`Go Lint`](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47619796328/job/145988065934), [`claims-check`](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47619796559/job/145988065808), [`pr-body-check`](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47619963191/job/145988587892) and [`CI Passed`](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47619796328/job/145988467807). To be re-checked after `review.md` is committed.

**Verdict: PASS.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #121 against #108. |
