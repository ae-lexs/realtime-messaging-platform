---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#150
created: 2026-12-12
---

# Work item 150: review against the ticket

**Spec source:** issue #150 (ticket template v0.x, with the work item's spec). **Diff:** PR #151, `main...23cd1cccde3594c96717e4d284c6fe4628847149`.
**Reviewer:** fresh-context Claude agent, 2026-12-12, spec, diff and PR body, plus the sources they link (#71 review attempt 2 at `4343c50`, `m60-dashboard.log` at `1529e99`, #71 and #150 issue bodies and comments, the dashboard template at the PR head). **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, all seven, plus evidence records. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. Three concerns, all cited: the fix to #71 review attempt 2 F1 ([review.md](https://github.com/ae-lexs/realtime-messaging-platform/blob/4343c50/docs/work/71/review.md)), the measurement-5 reading (option a on [#71's verify table](https://github.com/ae-lexs/realtime-messaging-platform/issues/71#issuecomment-7643954406)), threat class and appetite. No needs-human-approval. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1-2 pre-merge, item 3 test env, row D names `terraform/modules/dashboards/README.md` and its two bullets. |

**Grade:** usable as is. Two small inconsistencies: the evidence record and test plan say the promtool run covers "five RPC states" where the proof has four (N5), and the header still says "PR: none yet".

## Diff stat

`git diff --stat main...23cd1cc`: one file, `terraform/modules/dashboards/README.md`, 3 insertions, 2 deletions. One commit, `23cd1cc`.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Module docs | `terraform/modules/dashboards/README.md` | yes (row D) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none (documentation only) | The red half is the mutant of the offline PromQL proof: every NaN expectation set to "a number" fails, got `1` (NaN) for RPC A in the ratio and the p95 ([#150 comment](https://github.com/ae-lexs/realtime-messaging-platform/issues/150#issuecomment-7644580737)). | n/a; the spec's test plan asks for the mutant, not a red commit |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| No point only where a query has no sample: pods down or scrape missing (every tile) | README, "When a query has no points" | holds as written, with the `rate_window` lag and the saturation-tile scope left out (N1) |
| No point on a ratio whose error series was never exported | Same bullet; template's ratio queries are `errors / all` with no zero-fill (`golden-signals.json.tftpl` at `23cd1cc`, lines 53, 62, 87, 96) | holds (proof RPC B; reviewer re-run, idle RPC E with no 5xx series: no sample) |
| No point on the failed-latency tile for an RPC that never failed | Same bullet; template lines 231, 241 (`!~"2.."`, `!="OK"`) | holds (reviewer re-run, RPC G: no sample); "never" means since the pod started (N4) |
| NaN where the series exist and nothing moved: idle ratio (0/0), idle quantile (no observations) | README, "When a query returns NaN" | holds (proof RPC A: ratio and p95 NaN) |
| Idle RPC with pods up: traffic 0, ratio and latency NaN, or no point for a ratio with no error series | README, "An idle RPC reads 0, not a gap" | holds (proof A: traffic 0; reviewer E: traffic 0, ratio no sample); the last sentence's "Only" is pre-existing and incomplete (N2) |
| Ratio with an existing error series reads 0 while traffic goes on with no new errors | Same bullet | holds (proof RPC C) |
| No query change, no check change | Diff touches only the README | holds |
| #71's measurement 5 restated as "no points or NaN values" | [#71 issue body](https://github.com/ae-lexs/realtime-messaging-platform/issues/71), "Done when" | holds in the issue body |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | promtool run passes, mutant fails, CI green, PR comment with the run | Reviewer re-ran `promtool test rules` (prom/prometheus v3.5.0) on the posted test file: `SUCCESS`, exit 0. Mutant output in [#150 comment](https://github.com/ae-lexs/realtime-messaging-platform/issues/150#issuecomment-7644580737). `gh pr checks 151`: 22 of 22 pass on `23cd1cc` ([checks](https://github.com/ae-lexs/realtime-messaging-platform/commit/23cd1cccde3594c96717e4d284c6fe4628847149/checks)). | yes |
| 2 | #71's measurement 5 restated as "no points or NaN values" | [#71 issue body](https://github.com/ae-lexs/realtime-messaging-platform/issues/71) "Done when": "the ratio and latency queries return no points or NaN values (NaN once their series exist; which one, and what the console draws for NaN, is recorded: #150)". #71's spec is not in the repo (`docs/work/71/` holds only `review.md` on `main`), so that copy was not checked. | yes for the issue body; the spec copy not checkable from public sources |
| D | Documents: `terraform/modules/dashboards/README.md`, "When a query has no points" and "An idle RPC reads 0, not a gap" | Both bullets reworded and a "When a query returns NaN" bullet added, in the diff. They match the template's queries at `23cd1cc` and PromQL semantics for every state the spec names; nice-to-have imprecisions in N1-N4. | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | No Go code in the diff. |
| L2 A PR claim without a link to its source | no | Every checkable sentence in the PR body links a source or gives "(no link: reason)": the local `make` runs (also run in CI as `claims-check` and Terraform jobs), the failed-latency trade-off, the flag and the rollback criterion. Each link opened: `23cd1cc` README, #150, `4343c50` review F1, `1529e99` m60 L13-17, both Prometheus docs anchors, `c07d0cc`, issue comments 7644580737, 7643439397 (F2 → a) and 7643954406 (option a), #71 "Done when". The public-artifact check on the PR body: clean. |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have (not a safety finding) | **"on every tile when the pods are down or the scrape is missing" is too broad.** Instances: (1) the per-RPC tiles use `rate(…[5m])`, so for up to `rate_window` after the last sample they still return points (a decaying rate), not no point; (2) the saturation tiles read GKE system metrics (`kubernetes_io:container_*`, template lines 267, 291), not the app scrape, so a missing app scrape leaves them with points. Pre-existing wording (#71 review attempt 2 F3 noted the lag), now inside the new "only" list. | Reviewer promtool run: RPC P, last sample at 22 m, read at 25 m: traffic `0.00833`/s, not absent. Template at `23cd1cc`. | Optional: add "for up to `rate_window` after the last sample" and "(the saturation tiles need only the pods)". |
| N2 | nice-to-have (not a safety finding) | **The "only" cases of no point leave out an RPC not seen since the pod started.** Instances: (1) "When a query has no points" lists pods down, scrape missing, never-exported error series, never-failed RPC, but an RPC never called since the pod started has no series on every per-RPC tile, traffic included, and an RPC with no 2xx (gRPC `OK`) since pod start has no point on the success-latency tiles; (2) "Only with no data at all (pods down or scrape missing) does the traffic tile have no points" (pre-existing sentence) is wrong for that RPC's line after a restart. Relevant to measurement 5 if the dev window starts fresh pods and leaves an RPC unexercised. | README bullet 3's own premise: counters are exported "for every RPC seen since the pod started". | Optional: add "an RPC not called since the pod started" to the no-point list and qualify "Only". |
| N3 | nice-to-have (not a safety finding) | **The live NaN evidence comes from #60's zero-filled queries, not the current ones, and shows ratios only.** `m60-dashboard.log` was captured on `a8cb861`, when the template (from `a9de929`) still had the `* 0` zero-fill that `c07d0cc` removed. Under the current query the idle `AddMember`, with no error series, would read no point, not NaN. Lines 15 and 17 are the two ratio tiles; no quantile NaN is shown live. Instances: (1) README "When a query returns NaN" ("#60's live check shows such samples"); (2) PR body Why, bullet 2; (3) spec evidence record E1. The claim it supports (the backend returns a NaN sample, shown as `"v":null`) still holds. | `git log -S'* 0' -- terraform/modules/dashboards/golden-signals.json.tftpl`: `a9de929`, `c07d0cc`; m60 header `commit: a8cb861…`. | Optional: say "from #60's zero-filled queries" next to the citation. |
| N4 | nice-to-have (not a safety finding) | **The failed-latency tile is described only by its no-point case.** (1) It also returns NaN for a busy RPC whose failures stopped (failed series exist, none in the window), a state the README's general NaN clause covers but its examples ("a quantile of an idle RPC") don't; (2) "an RPC that has never failed" means "since the pod started", as the ratio sentence says. The promtool proof does not include this query (the PR body's trade-off says so). | Reviewer promtool run: RPC F (traffic throughout, one 404 at 2 m): failed p95 NaN at 25 m; RPC G (never failed): no sample. | Optional wording. |
| N5 | nice-to-have (not a safety finding) | Spec evidence record and test plan say "five RPC states"; the proof file and the PR body have four (A-D). Spec header still says "PR: none yet". | `promql-edge.test.yml` on the [#150 comment](https://github.com/ae-lexs/realtime-messaging-platform/issues/150#issuecomment-7644580737). | Correct the spec text when it is next touched. |

Every instance of each kind, in this one pass: over-broad "no point" scope (N1, two places); incomplete "only" list (N2, two places); evidence context for the NaN claim (N3, three places); failed-latency wording (N4, two places); spec text (N5, two places).

No critical or important findings. The README's central correction (0/0 and empty quantiles are NaN samples, not absences) is right for every state the spec names, matches the merged queries, and is proven offline; the reviewer's re-run of the proof passes.

## Raise the bar (not blocking)

- Extend `promql-edge.test.yml` with the reviewer's four extra states (idle RPC with no error series, failed-latency with stopped failures, never-failed RPC, pod gone for less than `rate_window`) and the CPU ratio of an idle container (reads 0, not NaN), so each README sentence has a row.
- In #71's dev window, also record whether the console's hover differs between a NaN sample and no sample, since the README now tells the two apart at the query level.

## Gate

- [ ] `review.md` committed on the PR head (to do by the orchestrator; this reviewer has no write access)
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: to check after the commit (currently 22 of 22 pass on `23cd1cc`, [checks](https://github.com/ae-lexs/realtime-messaging-platform/commit/23cd1cccde3594c96717e4d284c6fe4628847149/checks))

**Verdict: PASS.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-12 | Review attempt 1 of PR #151 against #150. |
