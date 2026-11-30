---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#60
created: 2026-11-30
---

# Work item 60: review against the ticket

<!--
Review template v0.2. Lives at docs/work/60/review.md and is committed to the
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

**Spec source:** issue #60 spec (`docs/work/60/spec.md`, with D1 a, D2 a, D3 c recorded). **Diff:** PR #66, `main...671a73b` (`main` = `a8cb861`).
**Reviewer:** fresh-context Claude reviewer, 2026-11-30, spec, diff and PR body, plus: the PR head checkout (read only), the context packet for #60 (E1 to E9, P1 to P4, U3), issue #60 comments 7265436864 and 7265494202, issue #47, PR #66 check rollup, and the `google_monitoring_dashboard` provider source at v6.50.0. **Attempt:** 3

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. One drift: Proposed solution item 1 still says "`dashboard_json` built with `jsonencode` from HCL"; the Changelog row (execute, review 1 F6) records the switch to a `templatefile` JSON template, but the body was not updated. Harmless; the changelog is explicit. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. D1 a, D2 a, D3 c cite https://github.com/ae-lexs/realtime-messaging-platform/issues/60#issuecomment-7265494202, which exists and records exactly those letters. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1 to 3 and D pre-merge; item 4 test env (post-merge). |

**Grade:** usable as is (the jsonencode wording in item 1 is superseded by the changelog).

## Diff stat

`git diff --stat origin/main...HEAD`: 19 files, +717 / -4.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Terraform module | `terraform/modules/dashboards/{main,variables,outputs,versions}.tf`, `README.md`, `golden-signals.json.tftpl` | yes (P4) |
| Wiring | `terraform/environments/dev/main.tf` (+10) | yes (P4) |
| Check and tests | `scripts/dashboard-check.sh`, `scripts/tests/dashboard-check.test.sh`, 7 fixtures, `Makefile` (`script-test`) | yes (spec item 4; not in P4, which predates the spec) |
| Documents | `docs/features/README.md`, `docs/adr/ADR-012.md` | yes (DoD row D) |
| Evidence log | none | expected: `m60-dashboard.log` is DoD item 4, post-merge |

Nothing in `internal/`, `cmd/`, `k8s/` (P4 holds).

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `4937ef1` | Test and 5 fixtures only, no `scripts/dashboard-check.sh` and no template: every case fails (reproduced: `CHECK=/nonexistent bash scripts/tests/dashboard-check.test.sh` gives `0 passed, 8 failed`). No `docs/work/60/red-*.log` committed. | yes (before `73308a9`) |
| `556443f` | Re-ran the 8-case test against `git show 556443f:scripts/dashboard-check.sh`: `6 passed, 2 failed` (unquoted-label-key and other-dotted-name exit 0) | yes (before the fix `af3af11`) |

At head: `bash scripts/tests/dashboard-check.test.sh` gives `8 passed, 0 failed`; the template reports `16 PromQL dataset(s) in 9 tile(s)`.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| One `google_monitoring_dashboard`, mosaic layout; inputs `project_id`, `name_prefix`, `namespace`=`messaging`, `job`=`chatmgmt`, `rate_window`=`5m` | `terraform/modules/dashboards/main.tf:15`, `variables.tf`, template `mosaicLayout` | holds |
| templatefile variables match main.tf | template uses exactly `display_name`, `job`, `namespace`, `rate_window`; `main.tf:18-23` passes those four; the check's `sed` (`scripts/dashboard-check.sh:18-19`) substitutes the same four | holds |
| Validations | `job`, `namespace` `^[a-z][a-z0-9-]*$` (no quote or brace can reach PromQL); `rate_window` `^([4-9]|[1-9][0-9]+)m$|^[1-9][0-9]*h$` (4m and up, or hours) | holds (`name_prefix` has none: N8) |
| Every dataset is `timeSeriesQuery.prometheusQuery`, REST and gRPC as two datasets per tile | template: 7 two-dataset tiles plus 2 saturation tiles, 16 datasets, no other query keys (check output) | holds |
| Traffic: `sum by ("rpc.method") (rate({__name__="…_count", job=…}[w]))` both paths | template tile 1 | holds |
| Errors (D1 a): REST `"http.response.status_code"=~"5.."`; gRPC `=~"UNKNOWN|DEADLINE_EXCEEDED|UNIMPLEMENTED|INTERNAL|UNAVAILABLE|DATA_LOSS"`, over all requests of that RPC | template tile 2: `(errors or all * 0) / all`, grouped by `"rpc.method"`; `*` binds tighter than `or`, so the zero fill is `or (all*0)`; labels match on `rpc.method` only. PromQL regexes are fully anchored, so the alternation is exact | holds |
| Client errors (D1 a): REST `4..`, gRPC any other non-`OK` | template tile 3: REST `=~"4.."`; gRPC `!~"OK|UNKNOWN|DEADLINE_EXCEEDED|UNIMPLEMENTED|INTERNAL|UNAVAILABLE|DATA_LOSS"`, which is exactly "non-OK minus the server-fault set" | holds |
| Latency p50/p95/p99 over successful requests (D3 c): REST `2..`, gRPC `OK` | template tiles 4 to 6: `histogram_quantile(q, sum by ("rpc.method", le) (rate({__name__="…_bucket", …, "http.response.status_code"=~"2.."}…)))` and `"rpc.response.status_code"="OK"`; `unitOverride` `s` | holds |
| p95 of failed requests (D3 c): REST non-`2..`, gRPC non-`OK` | template tile 7: `!~"2.."` and `!="OK"` | holds |
| Saturation CPU and memory, the spec's exact formulas | template tiles 8, 9: identical to spec item 2 with `${namespace}`, `${rate_window}`, `memory_type="non-evictable"` | holds (formula semantics: N4) |
| Dotted names use `{__name__="…"}`; dotted label keys quoted | every application-metric selector in the template; `by ("rpc.method")`, `"http.response.status_code"`, `"rpc.response.status_code"` all quoted | holds |
| Wiring with `depends_on = [module.project_services]`; created by `make deploy`, destroyed by `make teardown` | `terraform/environments/dev/main.tf:137-145`; `scripts/deploy.sh:35` and `scripts/teardown.sh:47` apply/destroy the whole env with no `-target`; `monitoring.googleapis.com` is enabled by project-services (P3) | holds |
| Check refuses a non-PromQL dataset, a bare dotted name, an unquoted dotted label key, a regex on `__name__`, a tile without datasets | `scripts/dashboard-check.sh:23-39`; fixtures pass/fail as expected; extra probes in the scratch dir: MQL `scorecard` refused ("no dataset"), backtick and single-quoted names refused (conservatively), `gridLayout` refused by a jq error (exit 5) | holds, with gaps N1 to N3 |
| Check: no false positives on the real template | template passes; float literals (`0.95`) and `kubernetes_io:` names are not flagged | holds (text tiles and PromQL scorecards are refused: N3) |
| PR body: "16 queries … all parse; 14 return data" | 16 datasets counted by the check | consistent (not re-run live by this reviewer) |
| PR body: ratio form `(errors or all * 0) / all` | template tiles 2, 3 | holds |
| Required checks green | PR #66 rollup at `671a73b`: adr-amendment, gitleaks, shared-scripts, Terraform Validate, Unit Tests, Build, Docker Build x4, Go Lint, Proto Lint, Substrate Boundary, CI Passed all SUCCESS | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | D1 to D3 answered by Alexis on the issue | issue #60 comment 7265494202 (D1 a, D2 a, D3 c) | yes |
| 2 | Module, wiring and the check, red then green; required checks green | commits `4937ef1` (red) → `73308a9` (green); `556443f` (red) → `af3af11` (green); PR #66 rollup all SUCCESS | yes (the check runs in `make script-test`, which CI does not run: N6) |
| 3 | `review.md` with no open critical or important | this file | yes, on commit |
| D | Documents: `docs/features/README.md`; ADR-012 v1.3 amendment | `docs/features/README.md:33-34` (where the dashboard is, its tiles, E1 to E4 quoting rules, the gRPC status key, unrouted REST has no `rpc.method`), and the Open items row; matches the template. `docs/adr/ADR-012.md`: header `**Amended**` has `2026-11-30 (v1.3 — …)`; `**Published**: v1.3`; body paragraph `**Stored form (v1.3).**` after §1.3's "a live read settles that form" paragraph; new Changelog row `| v1.3 | 2026-11-30 |` above v1.2 with **Reason:**, **Evidence:** (issue #60 comment 7265436864 exists, by ae-lexs, 2026-11-30T00:37Z, and states the stored form; PR #66 exists and is open), **Security change:** no. No earlier text removed (only the header lines are extended). `adr-amendment-check.sh origin/main HEAD`: `ok docs/adr/ADR-012.md … passed`. The published file is byte-identical to the vault source of record. | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no hit (no Go code, no key types in the diff) | |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | The regex-on-`__name__` test misses the quoted key form. `{"__name__"=~"http.server.*"}` passes the check (the pattern `__name__\s*[=!]~` cannot skip the closing `"`), yet Managed Prometheus would refuse it (E3) and the tile would show an error. | `scripts/dashboard-check.sh:33`; probe `probes/quoted-name-regex.json` → `ok` | Make the pattern `__name__"?\s*[=!]~`; add a fixture. |
| N2 | nice-to-have | The quote stripper `"[^"]*"` does not understand escaped quotes, so a label value containing `\"` shifts the pairing and can hide a bare dotted key. `{__name__="a\"", x="b"} + sum by (rpc.method) (foo{y="\"c"})` passes. Unlikely in this dashboard, but the check is the only guard. | `scripts/dashboard-check.sh:34`; probe `probes/escaped-quote.json` → `ok` | Use `"(\\\\.|[^"\\\\])*"` (escape-aware), plus single-quote and backtick literals; add a fixture. |
| N3 | nice-to-have | Underscore forms pass: `sum(rate(http_server_request_duration_count[5m]))` is accepted, although E2 shows it matches nothing, which is the most likely way to draw an empty tile. The spec only promised the dotted-form rule, so this is beyond the ticket. Separately, a text or section-header tile, or a PromQL `scorecard` (its `timeSeriesQuery` is not under `dataSets`), is refused as "no dataset", and a non-mosaic layout fails with a raw jq error (exit 5). | probes `underscore.json` → `ok`; `text-tile.json`, `scorecard-mql.json` → `no dataset`; `grid.json` → `jq: error … Cannot iterate over null` | Refuse `http_server_`/`rpc_server_` prefixes (or any known OTel name with `_` for `.`); let non-data widgets through; give non-mosaic layouts a clear message. |
| N4 | nice-to-have | The CPU tile divides a **sum** over pods by a **max** request (`sum by (container_name)(rate(…usage…)) / max by (container_name)(…request…)`), while memory uses max/max. With `replicas: 1` this is right, but during a rolling update (two pods of one Deployment) or any scale-up the CPU ratio reads up to N times too high and the two tiles mean different things. This is the spec's own formula, so it holds against the ticket. | template line 244; `k8s/base/*.yaml` `replicas: 1` | Use `sum/sum` for both (fleet ratio) or keep `pod_name` in both (per-pod). |
| N5 | nice-to-have | Unrouted REST requests have no `rpc.method` (E5), so they are summed into one series with an empty label. An unrouted 501 (E5: "unrouted 404/501") is a REST 5xx, so any client sending an unsupported method can make the server-fault tile show a 1.0 line with no legend. This follows D1 a literally, but E5 said the error panel "must handle series without rpc.method", and nothing in the tile or legend says what the blank line is. | template tile 2 (REST dataset); context E5 | Either `"rpc.method"!=""` in the server-fault numerator with an "unrouted" dataset of its own, or a legend template, before alerting is built on it. |
| N6 | nice-to-have | `make script-test` is not run by CI (no workflow references `scripts/tests/`), so `scripts/dashboard-check.sh` only guards the template when someone runs it locally. The feature README says it "keeps it PromQL only". Pre-existing for the other script tests; the spec only asked for `make script-test`. | `.github/workflows/ci.yaml` (no `script-test` step); `Makefile:157-160` | Add a `script-test` job, or at least a step that runs the dashboard check when `terraform/modules/dashboards/**` changes. |
| N7 | nice-to-have | Likely perpetual `terraform plan` diff. The provider's `monitoringDashboardDiffSuppress` (v6.50.0, locked) only drops keys the server **adds**; it cannot ignore keys the config has and the API omits. The template sets proto3 zero/default values the API is reported to drop: `"xPos": 0` (5 tiles), `"yPos": 0` (2 tiles), `"targetAxis": "Y1"`. No drift gate exists, so this is noise in every plan, not a failure. Unverified until the first apply (DoD 4). | provider source `google/services/monitoring/resource_monitoring_dashboard.go@v6.50.0` (`removeComputedKeys`); hashicorp/terraform-provider-google#16173 (open); template lines 7-8, 39, 69, … | At the DoD 4 apply, run a second `terraform plan` and record whether it says "No changes"; if not, drop the zero/default keys from the template. |
| N8 | nice-to-have | `display_name` is interpolated raw into a JSON string (`"displayName": "${display_name}"`), and `name_prefix` has no validation. A `"` or `\` in it gives invalid JSON at plan time. Today `local.name_prefix = "messaging-${var.environment}"`, so it cannot happen in dev. | `main.tf:19`; template line 2 | Validate `name_prefix` like `job`, or pass `jsonencode(...)` and drop the quotes in the template. |
| N9 | nice-to-have | The check renders the `.tftpl` with `sed`, not with Terraform's `templatefile`. A later `$${…}` escape or `%{ }` directive would render differently in the two, so the check would test something other than what is applied. | `scripts/dashboard-check.sh:18-19` | Document the restriction in the template's header comment, or have the test render with `terraform console` in the toolbox. |
| N10 | nice-to-have | Traceability: `docs/features/README.md` attributes the live read to "#47", but issue #47 has no comment recording it; the public record is issue #60 comment 7265436864, which the ADR cites. The PR body's test line ends "and green (8/8) ." with no SHA for the green commit (`af3af11`). | `docs/features/README.md:34` and the Open items row; `gh issue view 47 --comments` (none); `pr-body.md` Tests section | Cite the #60 comment in the README, and add `af3af11` to the PR body. |

No critical or important findings.

## Raise the bar (not blocking)

- Commit the live read (E1 to E9, redacted) as `docs/artifacts/evidence/m60-stored-form.log`, so the ADR v1.3 Evidence points at raw outputs, not only a spec-gate summary.
- U3 (whether dashboard tiles accept the quoted UTF-8 key in `by ("rpc.method")`) is settled only by the first apply; make "each tile renders, not just each query" an explicit line in the DoD 4 evidence log, with the screenshot.
- Make the test assert the failure reason (grep the expected message), not only the exit code, so a fixture that fails for the wrong reason is caught.
- Give the ratio tiles `unitOverride` `1` (or a percent) and threshold lines, and add `legendTemplate` so REST and gRPC lines are told apart in one tile (both datasets currently draw the same `rpc.method` labels).
- Mark the Open items row in `docs/features/README.md` as closed only after DoD 4 (the dashboard has not been applied yet).

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: <check run link>

## Changelog

| Date | Change |
|---|---|
| 2026-11-30 | Review attempt 3 of PR #66 against #60, head `671a73b`: pass; N1 to N10 nice-to-have. |
