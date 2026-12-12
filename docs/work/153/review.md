---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#153
created: 2026-12-12
---

# Work item 153: review against the ticket

**Spec source:** issue #153 (spec `schema_version: 1`, with its attempt 2 paragraph and decision row 4). **Diff:** PR #154, `main...23fb362` (README only); attempt 2's own diff `b7f3352..23fb362`.
**Reviewer:** fresh-context Claude reviewer, 2026-12-12. Context given: the spec, the full PR diff, attempt 2's diff, the published PR body, the review lenses and the review template. Also read, read-only: the PR head worktree at `23fb362` (`terraform/modules/dashboards/README.md`, `docs/artifacts/evidence/m71-dashboard.log`, `docs/artifacts/evidence/m60-dashboard.log`, `docs/work/153/review.md` for attempt 1's F1-F6, `git log`, `git diff --stat`, and a repo-wide grep for other copies of the old claims); the #153 issue body; issue comments 7643439397 (#71 gap probe), 7653495925 (#71 console read), 7644580737 (#150 promtool run), 7653603605 (#153 execute attempt 1), 7653712078 (#153 review attempt 1 and its decision table), 7654161655 (#153 execute attempt 2); PR #154's checks, files and live body via `gh`. I ran `public-artifact-check.sh` on the PR body and `adr-amendment-check.sh origin/main 23fb362` in the worktree. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. Context E1 now says "all eight latency datasets", which fixes attempt 1's miscount. The attempt 2 paragraph names F1 and F2 and what changes in L24, L26 and L27. Gaps: the header still says "**PR:** none yet" (PR #154 exists). The test plan describes only attempt 1's checks. Measurement 1 and the rollback criteria check the README against `m71-dashboard.log` only, while the PR body's Rollout adds "and the two console reads" for the new L27. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. Four rows, all `cited`. Row 4 (attempt 2) points to option a of #153 issuecomment-7653712078, and #153's body records it (its Decision row 5; the issue table has one extra row, so the numbering differs and the content matches). |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1, 2 and D. D now names all four bullets, "What the console draws" included. |

**Grade:** usable as is. The gaps above are bookkeeping (stale PR line, test and measurement rows not extended to L27) and do not change what the README must say.

## Diff stat

`git diff --stat origin/main...23fb362`: `terraform/modules/dashboards/README.md` 4 insertions, 4 deletions; `docs/work/153/review.md` +116 (the attempt 1 review, a work-item file).

| Area | Files | Inside the predicted set? |
|---|---|---|
| Docs | `terraform/modules/dashboards/README.md` L24-27 | yes. The spec names L24-26, and attempt 2 adds L27. No query, template, check or test change |
| Work item | `docs/work/153/review.md` | yes (review attempt 1, committed by the orchestrator) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none: doc-only. Attempt 1's red runs against `8065e41`, and attempt 2's against `b7f3352` | Attempt 1: #153 issuecomment-7653603605, `readme-quantile.check.sh` on `8065e41` gives `exit=1`, then PASS on `b7f3352`. Attempt 2: #153 issuecomment-7654161655 gives five FAIL lines on `b7f3352` (no-points lead, idle heading, gap-probe link, "empty space", console-read link) and `exit=1`, then `PASS` and `exit=0` on `23fb362`. Missing or empty input exits 2 | yes. Each red run is against the previous head, before the attempt's commit |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| L24 lead no longer says a missing series is the only cause (F1a) | `README.md:24`: "A query returns no point where a series it needs does not exist, and, on Managed Prometheus, where a latency quantile has no observations" | holds. The lead now covers the idle-quantile case listed below it |
| L24 idle-quantile case: on Managed Prometheus every latency quantile of an idle RPC, "whose series exist", has no points | `m71-dashboard.log` L44-51: p50, p95, p99 and failed p95, REST and gRPC, all `"series":0` in the idle instant read. L38-39: the same RPCs' traffic reads `"0"`, so their count series exist. L70-80: p95 and failed-p95 points only inside traffic runs | holds. The range read covers p95 only, and p50/p99 rest on the instant read. The citation says "70-81", but L81 is blank (F8) |
| L24 upstream returns NaN for a quantile with no observations, now cited (F5) | #150 issuecomment-7644580737: promtool, `prom/prometheus:v3.5.0`, RPC A p95 `!= bool` gives `1` (NaN), and the mutant fails | holds |
| L25 keeps only the 0/0 ratio case, and #71's NaN samples are cited | `m71-dashboard.log` L42-43 (`"v":"NaN"` on client-error ratios), L66-67 and L69 (NaN runs; L68 is a header); `m60-dashboard.log` L15 and L17 (`"v":null`) | holds |
| L26 heading scoped to traffic (F1b) | `README.md:26`: "An idle RPC's traffic reads 0, not a gap" | holds. The body says the ratios are NaN or have no point, and the latency quantiles have no points, so the heading no longer contradicts the body |
| L26 quantile sentence scoped to Managed Prometheus (F4) | `README.md:26`: "and, on Managed Prometheus, its latency quantiles have no points" | holds |
| L27 behaviour 1: short holes are drawn across. A synthetic 5-in-10 series drew one continuous line, and a stacked bar showed the holes with hover `-` | #71 issuecomment-7643439397: "a series present 5 minutes in every 10 returns 30 of 60 points, but the console's **line** charts draw straight across the missing stretches ... A stacked-bar chart of the same data shows the holes, and its hover reads `-` there" | holds. "synthetic" is inferred: the probe dashboard had "synthetic and real series", and the comment doesn't say which kind the 5-in-10 series was. The probe's own conclusion that a line's hover "shows no value" is no longer in the README, which is correct, because the comment shows a hover only for the bar chart |
| L27 behaviour 2: in window 5's idle periods (05:53-06:00, 06:09-06:23 UTC) the ratio and latency tiles drew nothing, with no line at 0, and a NaN ratio drew the same as a missing series | #71 issuecomment-7653495925: "Idle stretches draw nothing on the ratio and latency tiles: no line at 0 ... A NaN value and a missing series both show as empty space". The times come from `m71-dashboard.log` L57, L60 and L66-67 (REST ListChats and unrouted). The gRPC ratio's stretch is 05:54-06:00 (L69), and the Auth p95 stretches are longer (L71-72) | holds for what was observed. The lead sentence that frames the two observations goes further than its sources (F7) |
| L27 conclusion: an unbroken line does not prove every minute has a point, and empty space can mean NaN or no points | follows from the two reads above | holds |
| No other copy of the old claims in a living document | `grep` of the worktree for `quantile…NaN`, `straight across`, `drawn across` and `reads 0, not a gap`: hits only in README L24/L26/L27 (new text) and in frozen reviews `docs/work/150/review.md` and `docs/work/71/review.md` | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | `readme-quantile.check.sh` red on the previous head and green on the PR head; CI green | Red and green runs: #153 issuecomment-7653603605 (attempt 1) and issuecomment-7654161655 (attempt 2). `gh pr checks 154`: all 22 checks pass on `23fb362`, `CI Passed`, `pr-body-check`, `claims-check`, `Terraform Validate`, `adr-amendment` and `assignee-check` included | yes |
| D | Documents: README bullets "When a query has no points", "When a query returns NaN", "An idle RPC's traffic reads 0, not a gap", "What the console draws" | `README.md:24-27` reworded. Each matches `m71-dashboard.log` and the two console reads, apart from the nice-to-have wording in F7 and F8. The other bullets (L28-30) and the section lead (L22) say nothing about NaN, gaps or drawing | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | doc-only diff, no code |
| L2 A PR claim without a link to its source | no hard hit. Every checkable sentence carries a link or a `(no link: reason)`, and each link was opened. Weak spots, none blocking: (a) Rollout's "Definition of done" sentence cites #153 Status for "red on the base and green on the head for each attempt" and "merge-commit checks are green". The Status line names only the `b7f3352`→head run and "CI green", with no merge-commit checks (F6, partly open). (b) How Tested says the check "gains five checks". The linked script (issuecomment-7654161655) adds seven `if` checks after its "Attempt 2" comment, of which five failed on `b7f3352` (F9) | PR body, Rollout and verification; How Tested |

Script results (step 6):
- `public-artifact-check.sh` on the PR body (deny file set): `public-artifact-check: clean (1 input(s), 17 patterns)`, exit 0. The live PR body equals `pr-body.md` (`diff` empty).
- `adr-amendment-check.sh origin/main 23fb362` in the worktree: `no ADR changed between origin/main and 23fb362`, exit 0.

## Attempt 1 findings

| # | Attempt 1 | Now | Evidence |
|---|---|---|---|
| F1 | important: L24 lead "only where a series it needs does not exist"; L26 heading "An idle RPC reads 0, not a gap" | resolved | `README.md:24` lead adds the quantile cause. `README.md:26` heading reads "An idle RPC's traffic reads 0, not a gap". Red lines 1-2 on `b7f3352` in issuecomment-7654161655 |
| F2 | important: L27 said lines are drawn across stretches with no points, which contradicts the console read | resolved | `README.md:27` states both observations, each linked to its source (gap probe 7643439397, console read 7653495925). Scope approved under option a (#153 Decision row 5). Leftover wording, nice-to-have: F7 |
| F3 | important: PR body and spec E1 said "six" latency datasets | resolved | PR body Why: "all eight latency datasets (p50, p95, p99 and failed p95, for REST and gRPC)". Spec Context E1: "all eight". Log L44-51 |
| F4 | nice-to-have: L26 quantile sentence not scoped to the backend | resolved | `README.md:26` "on Managed Prometheus, its latency quantiles have no points" |
| F5 | nice-to-have: upstream-NaN sentence cited only the m71 log | resolved | `README.md:24` links #150 issuecomment-7644580737 |
| F6 | nice-to-have: (a) lint escape had a public record; (b) Rollout links didn't show what they are cited for | (a) resolved; (b) partly open | (a) PR body links issuecomment-7654161655, whose last line reads "`make lint` on `23fb362`: 0 issues". (b) Measurement plan now uses `(no link: spec kept with the work item, not published ...)`. The DoD sentence still cites #153 Status for items Status doesn't list (see Lenses, L2a) |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F6 | nice-to-have (carried, part b) | PR body Rollout: "the check is red on the base and green on the head for each attempt ... after the merge, the merge-commit checks are green" is cited to #153 Status. Status names only the `b7f3352`→head run and "CI green", with no merge-commit checks. The claims themselves are true: How Tested links both red and green runs | #153 body, Status; PR body, Rollout | Optional: link the two execute comments for "each attempt", and mark merge-commit checks `(no link: post-merge)` |
| F7 | nice-to-have | L27's lead sentences say a little more than their sources. (a) "Short holes inside a series are drawn across" and "Long stretches ... show as empty space" frame hole length as what decides between the two behaviours. No read shows that. The window 5 stretches are also holes inside a series: ListChats p95 has points 05:39-05:52 and 06:01-06:07, with nothing between them (`m71-dashboard.log` L73). The two reads also differ in series kind (synthetic vs real) and dashboard (probe vs copy of the deployed one). The PR body's Trade-offs says this ("no read isolates which matters"), but the README does not, so a reader may take "short is drawn across, long is empty" as the rule. (b) "Long stretches **with no points**" introduces an example whose ratio tiles do have points, NaN-valued (L66-69, `points=45`). The same sentence then says NaN draws like a missing series, so no reader is misled about what is drawn. Instances: `README.md:27` (both lead clauses); the PR body's What ("Short holes inside a series are drawn across ... Long idle stretches show as empty space") and the spec's attempt 2 paragraph carry the same framing. The README's actionable conclusion ("an unbroken line does not prove every minute has a point, and empty space can mean NaN or no points") is correct either way | `README.md:27`; #71 issuecomment-7643439397; #71 issuecomment-7653495925; `m71-dashboard.log` L66-69, L73; PR body, Trade-offs | Optional: add one clause to L27, e.g. "What separates the two (hole length, a synthetic or real series, or something else) has not been isolated", and change "Long stretches with no points" to "Long idle stretches (no points, or NaN)" |
| F8 | nice-to-have | The range-read citations run to line 81, which is blank. The range read is L55-80. Instances: `README.md:24` ("lines 44-51 and 70-81"); PR body Why ("L55-81" link); spec Context E2 and Measurement 1 ("L55-81"). `README.md:27` already cites "lines 55-80", so the README is inconsistent with itself | `m71-dashboard.log` L80-82 (L81 empty, L82 starts the "not read" section) | Optional: cite 70-80 and 55-80 |
| F9 | nice-to-have | PR body How Tested (and its source, #153 issuecomment-7654161655) says the check "gains five checks". The script in that comment adds seven checks after `# Attempt 2`: only-where lead, heading, quantiles-no-points, drawn-across, gap-probe link, empty space, console-read link. Five of them failed on `b7f3352`, which matches "five faults". The count of checks is wrong, and the count of faults is right | #153 issuecomment-7654161655, script and red output | Optional: "gains seven checks; five fail on `b7f3352`" |

Every instance of each kind, in one pass: for F7 and F8, the headings and lead sentences of all four touched bullets (L24-27), the section lead (L22), the untouched bullets (L28-30), the PR body and the spec were all checked. The instances are those listed. A repo-wide grep found no other living document with the old NaN-quantile or drawn-across claims.

No critical or important findings.

**Safety:** no safety finding. The threat class is `mistakes` (documentation). The diff changes README prose only. It ships no check, parser, guard or query, so no item's guarantee can be bypassed. Nothing in the diff reads input, so input cannot be read wrongly or accepted when it should be refused. The work item's `readme-quantile.check.sh` is not in the diff or CI. It refuses missing or empty input with exit 2 (issuecomment-7654161655). Its looseness is noted below.

## Raise the bar (not blocking)

- `readme-quantile.check.sh`'s "drawn across" check also accepts the old wording (`draws the line straight across`), so it passed on `b7f3352`. The check catches the old L27 only through the "empty space" and link checks. If it is kept as a guard, drop the alternative.
- L24's lead generalises "where a latency quantile has no observations" from the idle-RPC evidence. It also covers a busy RPC whose failures stopped (failed-latency tile), which no read observed on Managed Prometheus. One range read over such an RPC would confirm it.
- Isolate the console behaviour: one scratch series with 5-minute and 15-minute holes on the same line chart would show whether length decides it (F7).
- Carry over from attempt 1: a p50/p99 range row in the evidence, so "every latency quantile" rests on more than one instant read; and why Managed Prometheus drops a NaN quantile but keeps a NaN ratio.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (README L24-27 match `m71-dashboard.log` and the two console reads; nice-to-have wording F7, F8)
- [ ] Head still green after this commit: <check run link>

**Verdict:** PASS (no critical or important findings; nice-to-have F6 (part b), F7, F8, F9; no safety finding).

## Changelog

| Date | Change |
|---|---|
| 2026-12-12 | Review attempt 2 of PR #154 against #153. |
