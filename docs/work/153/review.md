---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#153
created: 2026-12-12
---

# Work item 153: review against the ticket

<!--
Review template v0.3 (v0.3: every instance of each kind of finding in one pass, #125). Lives at docs/work/153/review.md and is committed to the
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

**Spec source:** issue #153 (ticket template v1, spec `schema_version: 1`). **Diff:** PR #154, `main...b7f3352`.
**Reviewer:** fresh-context Claude reviewer, 2026-12-12, context given: spec, diff, PR body and review lenses only; also read (read-only) the PR head worktree (`docs/artifacts/evidence/m71-dashboard.log`, `docs/artifacts/evidence/m60-dashboard.log`, `terraform/modules/dashboards/README.md`, `git log`), issue #153 body and comments, comments 7644580737 (#150), 7646676247 (#150), 7653495925 (#71), 7653603605 (#153), and PR #154's check rollup via `gh`. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. Context row E1 miscounts the evidence ("all six latency datasets"; `m71-dashboard.log` L44-51 holds eight, p99 included), carried into the PR body (F3). |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes: three rows, all `cited`; none open. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes: items 1, 2 and D tagged; D names the three README bullets. |

**Grade:** usable with the gaps below. The spec puts README L27 ("What the console draws") out of scope, but the console read it cites as E4 contradicts L27, and this change adds a case that L27 now covers (F2).

## Diff stat

`git diff --stat origin/main...HEAD` in the PR worktree: 1 file, 3 insertions, 3 deletions.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Docs | `terraform/modules/dashboards/README.md` (L24-26) | yes (spec: the three "Reading the charts" bullets; no query, template, check or test change) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none (doc-only; the red check runs against the base, `8065e41`) | #153 issuecomment-7653603605: `readme-quantile.check.sh` on `origin/main` 8065e41 prints all three faults (NaN bullet, idle-RPC bullet, no-points bullet), `exit=1`; exit 2 on missing or empty input; PASS on `b7f3352` | yes (base run before the single commit `b7f3352`) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| No-points bullet gains the idle-quantile case, says upstream returns NaN, cites the log | `README.md:24` ("and, on Managed Prometheus, on every latency quantile of an idle RPC ... lines 44-51 and 70-81") | holds, but conflicts with the bullet's own lead sentence (F1) |
| NaN bullet keeps the 0/0 ratio and drops the quantile | `README.md:25` | holds |
| Idle-RPC bullet: "latency quantiles have no points" | `README.md:26` | holds. Not scoped to Managed Prometheus (F4), and the bullet's heading still says "not a gap" (F1) |
| Cited lines say what is claimed: `m71-dashboard.log` L42-43 (client-error ratios `"NaN"`, idle instant read) | log L42-43 | holds |
| L44-51 (latency datasets `series:0` while idle) | log L44-51: p50, p95, p99 and failed p95, REST and gRPC, eight datasets, all `"series":0` | holds for the README ("every latency quantile"). Does not hold for the PR body/spec's "all six ... (p50, p95 and failed p95)" (F3) |
| L55-81 (range read: ratios have NaN runs in idle minutes; p95 points only while traffic runs) | log L65-69 NaN[05:53-06:00], NaN[06:09-06:23]; L70-80 p95 runs only inside the traffic `num` runs of L56-62 (e.g. ListChats p95 05:39-05:52 and 06:01-06:07, traffic 05:39-05:52 and 06:01-06:08) | holds |
| L66-69 (range NaN runs on ratios) | log L66-67, L69 (L68 is the dataset header) | holds |
| L70-81 (range p95 no points while idle) | log L70-80 (L81 blank). Covers p95 and failed p95 only; p50/p99 rest on L44-49 alone | holds |
| `m60-dashboard.log` lines 15 and 17 show NaN ratios as `"v":null` (unchanged citation) | m60 L15, L17: `"v":null` on server-fault and client-error ratios | holds |
| Upstream Prometheus returns NaN for an idle quantile | #150 issuecomment-7644580737: promtool, `prom/prometheus:v3.5.0`, RPC A p95 `!= bool` gives 1 (NaN); mutant fails | holds (REST p95 only, which supports "same query shape"). The README cites only the m71 log for it (F5) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | `readme-quantile.check.sh` red on `main`, green on the PR head; CI green | Red/green: #153 issuecomment-7653603605. CI: PR #154 rollup shows `CI Passed`, `pr-body-check`, `claims-check`, `Terraform Validate` SUCCESS. One `assignee-check` run FAILURE, superseded by a later SUCCESS run of the same check | yes (re-check that the failed `assignee-check` run isn't required before merge) |
| D | Documents: `terraform/modules/dashboards/README.md`, the bullets "When a query has no points", "When a query returns NaN" and "An idle RPC reads 0, not a gap" | `README.md:24-26` reworded and matching `m71-dashboard.log`. Not consistent with the rest of the README: `README.md:24` lead sentence and `:26` heading (F1); `README.md:27` vs the console read (F2) | partly |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | doc-only diff, no code |
| L2 A PR claim without a link to its source | no hard hit: every checkable sentence carries a link or a `(no link: reason)`. Weak spots, none blocking: `make lint: 0 issues (no link: local run ...)` does have a public source (#153 issuecomment-7653603605 records it); the Rollout "Definition of done" and "Measurement plan" claims link #153, whose body has only the one-line "Done when" and no measurement plan or merge-commit-checks item; "Only the README's wording was wrong" is unlinked and contradicted by `README.md:27` (F2) | PR body, How Tested; Rollout and verification; Trade-offs |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | The new idle-quantile case contradicts two general rules left standing in the reworded bullets. (a) `README.md:24` lead sentence: "A query returns no point **only where a series it needs does not exist**". For an idle quantile the bucket series do exist (the same RPCs' traffic reads 0, log L38-39), yet the query has no points. A reader using the rule will diagnose an idle latency gap as pods down, a missing scrape or never-failed. (b) `README.md:26` heading "An idle RPC reads 0, **not a gap**", while its body now says the idle RPC's quantiles have no points (a gap) and its ratios are NaN (empty space per the console read). | `README.md:24`, `README.md:26`; `m71-dashboard.log` L38-39 vs L44-51 | Fix in this PR. Reword the L24 lead to "where a series it needs does not exist, or (Managed Prometheus) where the result would be NaN for a quantile", or similar. Scope the L26 heading to the traffic tile, e.g. "An idle RPC's traffic reads 0, not a gap". |
| F2 | important | `README.md:27` ("the console draws the line straight across a stretch with no points ... Read a stretch with no data from the hover, not from a break in the line") contradicts the console read that the spec (E4) and the PR body's Trade-offs cite: "Idle stretches draw nothing on the ratio and latency tiles: no line at 0 ... A NaN value and a missing series both show as empty space". L27 (c07d0cc, 2026-12-11) predates that read (2026-12-12T14:42Z). This PR moves the idle quantile into "no points", so L27 now tells readers how that case draws, and it is wrong. The PR body says "Only the README's wording was wrong" but doesn't mention that the README still contradicts its own cited source. | `README.md:27`; #71 issuecomment-7653495925; PR body, Trade-offs | Fix L27 in this PR (one sentence), or open a linked follow-up and say so in the PR body and the spec's scope line. The spec scopes L27 out, so Alexis may accept the follow-up route. |
| F3 | important | The PR body (Why) says "all six latency datasets (p50, p95 and failed p95, for REST and gRPC) return `"series":0`" and links L42-51. The linked lines show **eight** latency datasets with `"series":0`, p99 included (L48-49). The claim doesn't match its linked source. The spec's Context row E1 has the same miscount. The conclusion holds and is stronger, but the body misstates the evidence a reader is told to trust. | `m71-dashboard.log` L44-51; PR body, Why; spec, Context | Change to "all eight latency datasets (p50, p95, p99 and failed p95, for REST and gRPC)" in the PR body (and spec). |
| F4 | nice-to-have | `README.md:26` says the idle RPC's "latency quantiles have no points" without the backend scope that `README.md:24` gives ("on Managed Prometheus"; upstream returns NaN). On upstream Prometheus or Grafana (the README's stated portability goal, L4) the sentence is wrong. The PR body says "the README names the backend", which holds only for L24. | `README.md:4`, `:24`, `:26`; PR body, Why | Add "on Managed Prometheus" to L26, or "(NaN upstream; see above)". |
| F5 | nice-to-have | `README.md:24`'s "Upstream Prometheus would return NaN for a quantile with no observations" is backed only by the m71 log citation that follows, which holds no upstream data. Its source is #150's promtool run. | `README.md:24`; #150 issuecomment-7644580737 | Cite the promtool run (issue comment link) next to the upstream sentence. |
| F6 | nice-to-have | PR body L2 weak spots: (a) `make lint: 0 issues (no link: local run ...)` has a public record (#153 issuecomment-7653603605, last line), so the escape isn't needed; (b) the Rollout "Definition of done" and "Measurement plan" link #153, whose body has no measurement plan and no merge-commit-checks item, so the links don't show what they are cited for. | PR body, How Tested and Rollout; #153 body | Link the execute comment for lint; link the spec where it is published (or say `(no link: spec not yet committed)`). |

No safety finding. The threat class is `mistakes` (documentation). F1 and F2 can make a reader misdiagnose a chart, but the diff ships no check, parser or guard whose guarantee could be bypassed, nothing reads input, and nothing accepts input it should refuse. The work-item check `readme-quantile.check.sh` (not in the diff, not in CI) is a one-shot red/green text test. Its narrow phrase matching is listed under "Raise the bar".

## Raise the bar (not blocking)

- `readme-quantile.check.sh` matches only the two old phrasings (`histogram_quantile` returns NaN, `latency quantiles are NaN`) and any mention of "quantile" in the no-points bullet. A paraphrase such as "latency quantiles return NaN", or a no-points bullet that names a quantile only to say it is NaN, would pass. If it is kept as a regression guard, match `quantile[^.]*NaN` outside the upstream sentence, and assert "no points" next to "quantiles" in the idle-RPC bullet.
- Add a p50/p99 row to the range read (log L70-80 covers only p95 and failed p95), so the README's "every latency quantile" rests on more than one instant read.
- Record why Managed Prometheus drops a NaN quantile but keeps a NaN ratio (PR body Trade-offs leaves it unknown): one query of `histogram_quantile` over an all-zero `rate` against the Managed Prometheus API would settle whether the backend drops NaN from `histogram_quantile` specifically.
- Make the "every instance" pass cover headings and lead sentences of the touched bullets, not only the sentences that carried the old claim (F1 is that miss).

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (F1, F2, F3 open)
- [ ] Every document in the definition of done updated and matching the code (README L24/L26 inconsistent with themselves; L27 contradicts the console read)
- [ ] Head still green after this commit: <check run link>

**Verdict: FAIL** (three important findings: F1, F2, F3).

## Changelog

| Date | Change |
|---|---|
| 2026-12-12 | Review attempt 1 of PR #154 against #153. |
