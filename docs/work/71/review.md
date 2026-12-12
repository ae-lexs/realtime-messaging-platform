---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#71
created: 2026-12-12
---

# Work item 71: review against the ticket

**Spec source:** issue #71 (spec `docs/work/71/spec.md` in the work item, schema_version 1). **Diff:** PR #149, `main...3d3120bee4c76c54d7561ce08c54e99f02d25a2d`.
**Reviewer:** fresh-context subagent, 2026-12-12, given the spec, the diff, the PR body and the red log. To check claims it also read the head in a detached worktree, issue #71, `docs/artifacts/evidence/m60-dashboard.log` and `README.md` at the head, `gh pr checks 149`, and a `terraform validate` probe in `hashicorp/terraform:1.14`. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, all seven, plus a Context claim/source table. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. All six rows are `cited`; the #71 issue Decision table matches them. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes, items 1-3 and D. One inconsistency: row D tags the evidence README row for `m71-dashboard.log` as pre-merge, but item 3 makes that log a test-env item; the row cannot truthfully be written before the log exists (F1). |

**Grade:** usable with the gaps below (the D-row tagging, and the gap semantics in F2, which the spec states the same way as the README).

## Diff stat

`git diff --stat origin/main...HEAD`: 16 files, +551/−48, two commits (`488a19f` red, `3d3120b` green).

| Area | Files | Inside the predicted set? |
|---|---|---|
| Check | `scripts/dashboard-check.sh` | yes |
| Tests and fixtures | `scripts/tests/dashboard-check.test.sh`; 10 new fixtures; 2 modified (`good.json`, `fault-rule-ok.json`) | yes |
| Template | `terraform/modules/dashboards/golden-signals.json.tftpl` | yes |
| Module doc | `terraform/modules/dashboards/README.md` | yes |
| Evidence index | `docs/artifacts/evidence/README.md`: not in the diff | no (F1) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `488a19f` (test script and fixtures only) | `red-execute-1.log` (work item): 14 passed, 9 failed: no step, no step on a non-RPC dataset, zero-fill, no legend, wrong protocol, legend without the label, escaped legend in a `.json`, no unrouted label, position 0, each `exit=0 (want 1)`. "An escaped legend in a .tftpl renders and passes" passed at red, since the old check had no legend rule (F10). | yes (`3d3120b` is its only child) |

Green: `bash scripts/tests/dashboard-check.test.sh` at the head gives 23 passed, 0 failed; the check on the real template gives `ok, 16 PromQL dataset(s) in 9 tile(s)`. CI on the head: 22/22 pass, including `script-test` and `Terraform Validate`.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| All 16 datasets set `"minAlignmentPeriod": "60s"` | template, 16/16 after render | holds |
| The four ratio datasets drop `or … * 0` and become `errors / all` | template, "Errors: server-fault" and "Client errors" tiles | holds (semantics partly overstated, F2) |
| Each of the 14 per-RPC queries is wrapped in `label_replace(<q>, "rpc.method", "(unrouted)", "rpc.method", "")` | template, 14/14; the 2 saturation datasets are not | holds. The regex `""` is fully anchored, so only an absent or empty `rpc.method` is rewritten. On the ratio both sides are `sum by ("rpc.method")`, so the label-less series pair one-to-one and the outer rewrite names them; `histogram_quantile` keeps `rpc.method`. Correct. |
| `legendTemplate` is `REST $${rpc.method}` / `gRPC $${rpc.method}` on the matching metric | template, 7 + 7 | holds; whether the console resolves a dotted key is still open (as the PR says) |
| No tile writes `xPos` or `yPos` = 0 | template; 4 `xPos: 0` and 2 `yPos: 0` removed | holds |
| Rule: every dataset sets `minAlignmentPeriod` | `dashboard-check.sh` `^[1-9][0-9]*s$`; `0s`, `1m`, `0060s` refused | holds (any positive seconds accepted, F6) |
| Rule: no query zero-fills (`* 0`) | `\*\s*0([^0-9.]|$)`; `* 0` and `*0` refused | holds for the literal form (F5) |
| Rule: grouped `by ("rpc.method")` needs the protocol legend and the unrouted rewrite | per-RPC branch; swapped, stray-text and missing legends refused, missing `label_replace` refused; extra grouping labels accepted | holds; stricter than the spec (exact equality, not "starting"), F7 |
| Rule: no tile at position 0 | third jq block; `xPos 0` and `yPos 0` refused | holds |
| Rule: a `.tftpl` renders `$${` as `${` | sed sets `$${` aside first; `$${job}` stays literal, as in `templatefile`; works with macOS sed | holds for the escape; an unescaped `${rpc.method}` passes (F8) |
| Module README describes the behaviours | README "Reading the charts (#71)" | present; "an idle stretch draws no points" does not hold in general (F2); "refuses a template that breaks any of these" overclaims (F5, F6) |
| Evidence README row for the new log | not in the diff | does not hold (F1) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | New tests fail first, then pass; `make script-test` and CI green | red 9 fail → 23/0 at the head; CI all pass | yes |
| 2 | Template passes the check with all five rules | check on the template: ok, 16 datasets | yes |
| 3 | (test env) measurements 1-5 in `m71-dashboard.log` | not pre-merge | n/a; measurement 5 at risk (F2) |
| D | Documents: module README; evidence README row | README updated but overstates (F2, F5, F6); evidence README not updated (F1) | no |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | yes | rollback criteria linked to #71, which states none (F3); "10 cases and 11 fixtures" count (F4); "(no link: probe logs kept with the work item)" points at nothing a reader can open (F9) |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | Row D's evidence README row for `m71-dashboard.log` is tagged pre-merge but is not in the diff | diff stat; spec, Definition of done, row D | re-tag that half of D as test env, next to item 3, or add the row now marked pending |
| F2 | important | The gap mechanism does not give gaps (or "no line") while the services are up. The OTel SDK exports cumulative counters every interval for every attribute set seen since the process started, so an idle RPC reads `rate = 0`, not absent; a `5xx` series that existed once keeps reading 0 after the errors stop. The README says "an idle stretch draws no points" and "an RPC with no errors in the window draws no line rather than a 0"; the spec says the same, and measurement 5 (idle with pods up) is likely to read 0s on the traffic tile | `m60-dashboard.log`: the traffic dataset (never zero-filled) shows `{"k":"ChatMgmtService/AddMember","v":0}`; README diff, Gaps bullet | reword the README to say when each holds; restate measurement 5's expectation to match; a different lever for idle-while-up gaps would be a decision change |
| F3 | important | L2: "Rollback criteria: revert if a tile returns no data … ([#71])": #71 states no rollback criteria | issue #71; PR body, Rollout and verification | mark it "(no link: decided at execute)" or link a real source |
| F4 | nice-to-have | "adds 10 cases and 11 fixtures": `488a19f` adds 10 fixture files and modifies 2 | `git show 488a19f --stat` | correct the count |
| F5 | nice-to-have | The zero-fill rule matches only `* 0` before a non-digit, non-dot: `* 0.0`, `0 * all`, `all - all`, `or vector(0)` on a non-RPC dataset pass; a hex `* 0x10` is refused | reviewer's mutants (not committed) | widen the rule or narrow the README sentence |
| F6 | nice-to-have | The step rule accepts any positive seconds (`"1s"` passes); the decision is 60 s | mutant `1s` rc=0; spec Decision "Step = 60 s" | pin to `60s` or at least 60 s, or reword the README |
| F7 | nice-to-have | The spec's live fallback (copy to `rpc_method`) would escape or be refused by the per-RPC rules: grouping `by (rpc_method)` with no legend and no `label_replace` passes | mutant rc=0 | say the fallback carries a check change, or accept either form |
| F8 | nice-to-have | An unescaped `${rpc.method}` legend in a `.tftpl` passes the check (sed leaves unknown `${…}`), while `templatefile` fails on it; CI's `terraform validate` catches it | mutant rc=0; validate probe: "vars map does not contain key \"rpc\"" | optional: refuse any `${` left after rendering |
| F9 | nice-to-have | L2: the live-probe claims say "(no link: probe logs kept with the work item)", but nothing is committed where a reader can open it | `docs/work/71` absent at the head | commit the probe logs or say they are local only |
| F10 | nice-to-have | The render rule has no red case of its own; the green suite still guards it indirectly | red log, the `.tftpl` case PASS | none needed |
| F11 | nice-to-have | Contrived false passes: the unrouted regex's greedy `.*` accepts `label_replace(A, …) or label_replace(x, …)`; the protocol is REST whenever `http.server.` appears anywhere, including a gRPC query's string literal | mutants rc=0 | optional: classify by `__name__`, check the top-level call |

Every instance of each kind is listed in this one pass: zero-fill spellings (F5), L2 hits (F3, F4, F9), rule-scope gaps (F6, F7, F8, F11).

## Raise the bar (not blocking)

- Render a `.tftpl` with the real `templatefile` (e.g. `terraform console` in the toolbox) in `make script-test`, so the check reads exactly the deployed JSON; closes F8 and the rest of #67 N9.
- Derive the expected step from `variables.tf` instead of hard-coding it.
- A fixture per zero-fill spelling (F5) and one for the fallback label form (F7).

## Gate

- [x] `review.md` committed on the PR head (this file)
- [ ] No open critical or important findings (F1, F2, F3 open)
- [ ] Every document in the definition of done updated and matching the code (F1; README overstates, F2, F5, F6)
- [x] Head green on `3d3120b`: all 22 checks pass

**Verdict:** FAIL (blocking: F1, F2, F3)

## Changelog

| Date | Change |
|---|---|
| 2026-12-12 | Review attempt 1 of PR #149 against #71. |
