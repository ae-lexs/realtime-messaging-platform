---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#71
created: 2026-12-12
---

# Work item 71: review against the ticket

**Spec source:** issue #71 and the spec (`spec.md`, the ticket's full form). **Diff:** PR #149, `origin/main...63ee1977973d6eee769ea709d28c2c1b30da978b`.
**Reviewer:** fresh-context Claude agent, 2026-12-12. Context given: the spec, the whole diff, attempt 2's own diff (`00ce792..63ee197`), the published PR body, the red log. Also read: the head in a detached worktree, issue #71 and its comments, PR #149's comments and checks, `docs/artifacts/evidence/m60-dashboard.log`. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. Every context claim names a source (issue decision table, API reference, files at `1529e99`, triage comments). |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. All nine rows are `cited`. The three attempt 2 rows (F2 → (a), legend form, gap rendering) link [issuecomment-7643439397](https://github.com/ae-lexs/realtime-messaging-platform/issues/71#issuecomment-7643439397), recorded "under Alexis's delegation". Issue #71 has no labels (`gh issue view 71 --json labels` → `[]`). |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1 and 2 are pre-merge, item 3 is test env (it now holds the evidence README row: attempt 1 F1), and row D (module README) is pre-merge. |

**Grade:** usable with one gap. Measurement 5 and row D say that a 0/0 ratio or quantile returns "no points" ("0/0, no samples"). In PromQL, 0/0 is NaN, and `histogram_quantile` over zero observations returns NaN, so the query returns a series with NaN values. The repo's own evidence shows this (F1 below). The README inherits the wording. Minor and stale: the spec header and the issue's Status still say "PR: none yet".

## Diff stat

`git diff --stat origin/main...63ee197`: 38 files, +1388 / −52.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Template | `terraform/modules/dashboards/golden-signals.json.tftpl` | yes |
| Check | `scripts/dashboard-check.sh` | yes |
| Tests and fixtures | `scripts/tests/dashboard-check.test.sh`, 33 files in `scripts/tests/fixtures/dashboard/` | yes |
| Documents | `terraform/modules/dashboards/README.md` | yes (row D) |
| Review record | `docs/work/71/review.md` (attempt 1) | yes (review stage output) |
| Evidence log and README row | not in the diff | correct: DoD 3 is test env |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `d1ee565` (tests and fixtures only: `git show --stat d1ee565`) | `red-execute-2.log` and [PR comment 7643647895](https://github.com/ae-lexs/realtime-messaging-platform/pull/149#issuecomment-7643647895): 13 passed, 28 failed. Reproduced by the reviewer from `git archive d1ee565` in scratch: the same 13/28, with the same case-by-case PASS/FAIL. | Yes. `d1ee565..63ee197` changes only the check, the template and the README, not the tests (`git diff --stat d1ee565 63ee197`). |

The 28 failures include every case for a new attempt 2 behaviour. The 13 that pass are #60/#70 cases, the unchanged template, and the empty-file and missing-file cases (see F2).

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| 14 per-RPC datasets, each `label_replace(label_replace(<q>, "rpc.method", "(unrouted)", "rpc.method", ""), "rpc_method", "$1", "rpc.method", "(.*)")`, with the unrouted wrapper inside and the copy outside | `golden-signals.json.tftpl`, all 7 per-RPC tiles × 2 | holds |
| Legend `REST $${metric.labels.rpc_method}` on `http.server.*` and `gRPC $${…}` on `rpc.server.*` | template: 7 + 7 exact matches (grep) | holds |
| All 16 datasets set `"minAlignmentPeriod": "60s"` | template: 16 matches | holds |
| No zero-fill; ratios are `errors / all` | template: no `* 0` (grep) | holds |
| No tile writes `xPos` or `yPos` = 0 | template: none (grep); the first tile omits both | holds |
| Check: step exactly `60s` on every dataset | `dashboard-check.sh` `(.minAlignmentPeriod // "") != "60s"`; mutant `60.0s` refused | holds |
| Check: no `* 0` (with or without the space) | regex `\*\s*0([^0-9.]|$)` | holds; other spellings are documented as undetected |
| Check: per-RPC legend exactly `<proto> ${metric.labels.rpc_method}` | exact string equality; mutant with a trailing space refused | holds |
| Check: exactly the two wrappers, in order, the copy once | anchored `capture` plus the "copy twice" test, then the anchored unrouted regex on the inner part | holds (it rejects a reorder, a missing wrapper, a different regex or a double copy) |
| Check: no position 0 | `select(.xPos == 0 or .yPos == 0)` | holds for numbers (a string `"0"` passes: F4) |
| Check: a `.tftpl` renders `$${` as `${`; an unescaped `${` that is not a module variable is refused | sed sets `$${` aside as `\x01`, substitutes the four variables that `main.tf` passes (`display_name`, `job`, `namespace`, `rate_window`), refuses any `${` left, then restores | holds (it works with BSD sed too; the reviewer ran it on macOS `/usr/bin/sed`) |
| Tests: #71's cases pass only if every output line carries their own message | `only()` sets `ONLY=1`; `grep -vqF` fails on any other line. Proven with a wrapper check that adds an unrelated line to each refusal: 14 passed / 27 failed, so every `only` refusal case failed as it should | holds |
| Green: 41 passed, 0 failed; the real template passes | reviewer's run at the head: `41 passed, 0 failed`; `dashboard-check.sh golden-signals.json.tftpl` → `ok, 16 PromQL dataset(s) in 9 tile(s)` | holds |
| CI green | `gh pr checks 149`: all 22 checks pass, including `script-test`, `Terraform Validate` and `pr-body-check` | holds |

### PR body claims (lens L2)

Every checkable sentence has a link or a `(no link: reason)` a reader can judge. Checked against their sources:
- Legend probe and gap probe → issuecomment-7643439397: consistent with the probe table and the gap paragraph, and with the template.
- F2 table → issuecomment-7643014023: exists; it holds the (a)/(b) question.
- Red/green output → PR comment 7643647895: matches the reviewer's re-run. **Partly inaccurate wording:** "every #71 case failing" (F2).
- Edge-case table: every linked fixture exists and makes the single change its row names (each fixture diffed against `good.json`). Exceptions are in F2.
- "declined as nice-to-haves ([#71 decision table])": the issue body's decision table has that row.
- Rollback criteria: "(no link: decided at execute)". Attempt 1 F3 is resolved.
- The public-artifact check (`scripts/public-artifact-check.sh` with the operator deny file) on the PR body, issuecomment-7643014023, issuecomment-7643439397 and PR comment 7643647895: `clean (4 input(s), 17 patterns)`.

### Attempt 1 findings

| Attempt 1 | Now |
|---|---|
| F1 (evidence README row tagged pre-merge, not in diff) | Resolved. Spec DoD 3 (test env) now holds the README row; the PR body's Rollout says so. |
| F2 (idle RPC reads 0, not a gap) | Resolved for the traffic tile: decision (a) is recorded on the issue; the README says "An idle RPC reads 0, not a gap"; measurement 5 expects traffic 0 with pods up. A new imprecision about the ratio/latency tiles is F1 below. |
| F3 (rollback criteria cite a false source) | Resolved: "(no link: decided at execute)". |
| F6, F7, F8 (nice-to-haves) | Resolved: the step is pinned to `60s`; the copy form is required; an unescaped `${` is refused. |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Tests fail first, then pass; `make script-test` and CI green | red at `d1ee565` reproduced; 41/0 at the head; `script-test` and all CI checks pass | yes |
| 2 | The template passes the check with all five rules | `dashboard-check.sh golden-signals.json.tftpl` → ok | yes |
| 3 | (test env) Measurements 1-5 live; evidence log and its README row | not due pre-merge | n/a |
| D | Documents: module README (gaps, legend names, unrouted label, plan-diff rule; when a query has no points; idle RPC with pods up reads a real 0; line charts draw across missing points) | `terraform/modules/dashboards/README.md`, "Reading the charts (#71)" and the check paragraph. Every behaviour is covered; the legend, unrouted, position, step and check sentences match the code. "a ratio or quantile has no traffic under it (0/0)" → "no point" and "The ratio and latency tiles have no points for an idle RPC (0/0, no samples)" do not hold at the query level (F1). | partly (F1) |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | no (wording accuracy in F2, not a missing link) | PR body |
| Public artifacts (stage rule) | no | the check passes clean on the PR body and the three attempt 2 comments |
| ADR amendments (stage rule) | no | `adr-amendment-check.sh origin/main 63ee197`: "no ADR changed" |
| K1 fail closed | no (in class) | Missing or empty files: refused. Unreadable `.json` and `.tftpl`: refused (`cat`/`sed` fail under `set -e`, exit 1; no fixture, see N5). Invalid JSON: refused. A non-mosaic layout: jq error, exit 5. A string `"0"` position is accepted (F4, out of class). |
| K2-K5 | no | no make, no multi-step write sequence, no `$()` passed to make |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important (document contradicts behaviour; not a safety finding) | **The README (row D) and measurement 5 say that a 0/0 ratio or quantile returns no point; in PromQL it returns a NaN value.** Instances: (1) README, "When a query has no points": "A query returns no point where it has no sample: … or a ratio or quantile has no traffic under it (0/0)". (2) README, "An idle RPC reads 0, not a gap": "The ratio and latency tiles have no points for an idle RPC (0/0, no samples)": once the error series or the 2xx bucket series exists, an idle RPC gives `0/0` = NaN and `histogram_quantile` over zero observations = NaN, a sample with a NaN value, not "no samples". (3) Spec measurement 5, expected value: "the ratio and latency datasets return no points there (0/0, no samples)". A PromQL range query will return NaN values there, so the measurement as written is set to fail or be misread. (4) Spec row D, "a 0/0 ratio or quantile" as a no-points case. (5) PR body Rollout ("the ratio and latency tiles have no points") and the issue's "Done when" share the claim. That is console-level, so it may still hold if the console doesn't draw NaN, but nothing has checked it. | `docs/artifacts/evidence/m60-dashboard.log` lines 15 and 17: the zero-filled ratio for the idle `ChatMgmtService/AddMember` (traffic `v:0`, line 13) and for `unlabelled` returns a series with `"v":null` (NaN through jq), counted in `series=10`. This is Managed Prometheus returning a point for 0/0. Prometheus docs, `histogram_quantile`: zero observations → NaN. This is attempt 1 F2's kind again: a document claims an absence of data where the backend returns a value. | Reword the README: for 0/0 the query returns NaN, which the line chart does not draw as a value, or whatever the dev-window read shows; an absent error series gives no point. Restate measurement 5's expectation as "no points or NaN values" and record which one live. The spec rows go back to spec (`manifest.sh reopen … spec`) or are corrected with the README. No query change. **Safety:** no; nothing is accepted that should be refused, and the threat class (`mistakes`) is not touched. |
| F2 | nice-to-have | The PR body's evidence for the tests overstates in three places. (1) "with every #71 case failing": the red run passes "an empty file is refused" and "a missing file is refused", which the table lists as #71's `.tftpl render` Empty/Missing cases. PR comment 7643647895 itself calls them "guards the check already had". (2) Those two cells use `empty.json` and `does-not-exist.json`, which never reach the `.tftpl` branch (the `-s` guard runs before it). (3) "No zero-fill → Duplicate: on a non-RPC dataset too" links the same fixture as the Malformed cell (`zero-fill-nospace.json`), so it is not a separate duplicate case. | red log; `dashboard-check.sh` line order; fixture diffs | Reword (PR body only; fixable without a commit). |
| F3 | nice-to-have | README: "hovering there shows no value" is stated for the line charts, but the probe recorded hover `-` only for the stacked-bar chart ("its hover reads `-` there"). The comment's own summary sentence also says "hover shows no value" without an observation behind it. Also, "returns no point where it has no sample" leaves out the lag: `rate(…[5m])` keeps returning points for up to `rate_window` after the last sample. Measurement 5 allows for it (`≥ rate_window + 2 min`); the README does not. | issuecomment-7643439397, gap paragraph; README | Say "hover shows no value (observed on the bar chart)", or confirm it on a line tile in the dev window; add "for up to `rate_window` after the last sample". |
| F4 | nice-to-have (contrived; outside the `mistakes` class) | Mutants that pass: `"xPos": "0"` (a string; proto JSON would take it as 0); `0 * vector(1)` zero-fill (the README limits the claim to the literal `* 0`); a per-method dataset with no `by ("rpc.method")` (e.g. raw `rate(...)`) gets no legend or wrapper checks (the spec scopes the rules to datasets grouped by `rpc.method`); a `%{ … }` template directive in a `.tftpl` passes the sed render; `"tiles": []` passes (a #60 behaviour, unchanged). None is input an honest author or the factory would plausibly produce, so none is an in-class safety finding. | `mut/` in the reviewer's scratch: each rc=0 | Optional; see Raise the bar. |
| F5 | nice-to-have | K1 asks for an unreadable-file fixture; there is none. The behaviour is fail-closed (reviewer: `chmod 000` copies of a `.json` and a `.tftpl` → exit 1), but the error is `cat`'s or `sed`'s, not the check's. | reviewer's run | Optional: add the case and an explicit `[[ -r ]]` message. |
| F6 | nice-to-have | Tracker and spec staleness: issue #71's Status reads "Stage: spec · PR: none yet", and the spec header says "PR: none yet", while PR #149 is open at attempt 2. Attribution is uneven too: the spec says the probe was "read in the console by Alexis", but issuecomment-7643439397 (agent account) does not say who read it. | issue body; spec header | Update the status line; name the reader in the record. |

Every instance of each kind, in this one pass: query-level "no points" claims for NaN (F1, five places); test-evidence wording (F2, three places); unobserved or imprecise rendering wording (F3, two places); out-of-class acceptances (F4, five mutants); missing K1 fixture (F5); stale records (F6, two places).

## Raise the bar (not blocking)

- Render a `.tftpl` with the real `templatefile` (`terraform console` in the toolbox) in `make script-test`. That closes the `%{` gap (F4) and the rest of #67 N9.
- Pick the per-RPC datasets by metric family (`__name__` on `http.server.*` / `rpc.server.*`), not by the `by ("rpc.method")` text, so a new per-method dataset can't skip the legend and wrapper rules.
- Refuse a position that is not a positive integer (string, negative, zero), and refuse a dashboard with no tiles.
- Record in the m71 evidence log how the console draws a NaN point on a line tile, so the README's statement can link it.

## Gate

- [ ] `review.md` committed on the PR head (the reviewer is read-only; the orchestrator commits it)
- [ ] No open critical or important findings: F1 is open (important; not a safety finding, outside the landing condition's critical/safety bar)
- [ ] Every document in the definition of done updated and matching the code: the README is updated; F1's sentences do not hold
- [x] Public-artifact check clean on the PR body and the attempt 2 comments
- [x] ADR amendment check passes (no ADR changed)
- [x] Head green before this commit: [checks on 63ee197](https://github.com/ae-lexs/realtime-messaging-platform/commit/63ee1977973d6eee769ea709d28c2c1b30da978b/checks) (all 22 pass); re-check after the commit

No critical finding and no safety finding (in class or out). Under the landing condition (stages/review.md, standing rules), attempt 2 has nothing that stops it for Alexis; F1 is a wording fix in the README and in the spec's measurement 5.

**Verdict:** FAIL (blocking: F1, important: the README and measurement 5 say a 0/0 ratio or quantile returns no point, but PromQL returns NaN, as the m60 evidence shows; not a safety finding)

## Changelog

| Date | Change |
|---|---|
| 2026-12-12 | Review attempt 2 of PR #149 against #71. |
