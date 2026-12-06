---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#52
created: 2026-12-06
---

# Work item #52: review against the ticket

**Spec source:** `docs/work/52/spec.md` (spec template v0.1), context packet `docs/work/52/context.md`, issue https://github.com/ae-lexs/realtime-messaging-platform/issues/52 and its decision comment https://github.com/ae-lexs/realtime-messaging-platform/issues/52#issuecomment-7453034157. **Diff:** PR https://github.com/ae-lexs/realtime-messaging-platform/pull/120, `6a8af74...5f4df4f`.
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, context packet, issue, diff, PR body, CI runs, factory review template, lenses and K1-K5. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes; rollback criteria and changelog too |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: required check and broken-fixture proof cited to Alexis (2026-11-29, issue #52); own workflow and job, keeping per-check suite steps, decided by the agent in issuecomment-7453034157; appetite cited to the issue Status |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: items 1-2 pre-merge, item 3 after merge by an admin, D row names `CONTRIBUTING.md` |

**Grade:** usable as is. Minor: the spec's header still says "PR: none yet" (expected at spec time).

## Diff stat

`git diff --stat 6a8af74...5f4df4f`: 2 files, 29 insertions, 0 deletions. The red commit d35ccf0 also touched `scripts/tests/fixtures/dashboard/good.json`; 5f4df4f restores it, so it is absent from the net diff.

| Area | Files | Inside the predicted set? |
|---|---|---|
| CI | `.github/workflows/script-test.yaml` (new, 28 lines) | yes (context P-n) |
| Docs | `CONTRIBUTING.md` (+1 line, item 19) | yes |
| Fixture (red commit only) | `scripts/tests/fixtures/dashboard/good.json` | yes; net zero at the head |
| `internal/`, `cmd/`, `terraform/` | none | yes |

**Fixture byte identity:** the blob of `scripts/tests/fixtures/dashboard/good.json` is `50f8264340c6718ea229979d8656c340d243d773` at both 6a8af74 and 5f4df4f; `git diff 6a8af74 5f4df4f -- scripts/tests/fixtures/dashboard/good.json` is empty. In d35ccf0 the file's blob is `4bc775392d9e160db8aa4f3ce8afc262c8c4a57d`, the same as `scripts/tests/fixtures/dashboard/non-promql.json` on main, as the commit message says.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| d35ccf0 | Run https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47618418381 (event `pull_request`, head d35ccf0, job `script-test` = failure): `gitleaks-scan`, `hook-check`, `inspect` pass, then `FAIL a PromQL-only dashboard passes exit=1 (want 0) dashboard-check: traffic: non-PromQL query (timeSeriesFilter)`, `dashboard-check: 12 passed, 1 failed`, `make: *** [Makefile:184: script-test] Error 1`, process exit code 2 | yes: d35ccf0 is the first commit on the branch; the workflow and the broken fixture land together, the restore in 5f4df4f. It fails for the stated reason and in a suite (dashboard-check) that no other workflow runs |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| Workflow `script-test.yaml`, job `script-test`, on every PR to `main` and every push to `main`, runs `make script-test` | `.github/workflows/script-test.yaml` (`on.pull_request.branches: [main]`, `on.push.branches: [main]`, job id and name `script-test`, step `run: make script-test`) | holds |
| Triggers and permissions match the repo's other check workflows | Same `on:` block, `permissions: contents: read`, `actions/checkout@v7` with `persist-credentials: false`, `runs-on: ubuntu-latest` as `claims-check.yaml` and `shared-scripts.yaml`; no `pull_request_target`, no secrets. `timeout-minutes: 15` against a 2m29s run | holds |
| The green head runs every suite in `make script-test` and passes | Run https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47618505400 (head 5f4df4f, success): all 12 `Makefile` `script-test` suites print a summary in order, gitleaks-scan 7/0, hook-check 7/0, inspect 20/0, dashboard-check 13/0, pr-body-check 31/0, pr-title-check 23/0, branch-name-check 25/0, assignee-check 16/0, govulncheck 34/0, tmp 61/0, mktemp-check 25/0, claims-check 20/0; no `FAIL ` line | holds |
| Red commit breaks a fixture in a suite CI doesn't run (P1); green restores it (P2) | see Red-first proof and fixture byte identity | holds |
| CONTRIBUTING CI/CD Pipeline list names the job | `CONTRIBUTING.md` item 19 | holds |
| Out of scope respected: not made required; per-check suite steps kept | No branch-protection change; no other workflow edited | holds |
| Measurement plan 1: suites CI runs 8 of 12 → 12 of 12 | `git grep` at 5f4df4f: no other workflow names gitleaks-scan, hook-check, inspect or dashboard-check tests; run 47618505400 runs all 12 | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | `script-test` workflow running `make script-test` | `.github/workflows/script-test.yaml` at 5f4df4f | yes |
| 2 | Red run with a broken fixture linked; green head | PR body "How Tested" links d35ccf0 and run 47618418381; `gh pr checks 120`: `script-test` pass (run 47618505400) and every other check pass | yes |
| 3 | `script-test` a required check | after merge, by an admin; PR body "Rollout and verification" and CONTRIBUTING item 19 both say so | n/a pre-merge |
| D | Documents: `CONTRIBUTING.md` CI/CD Pipeline list | Item 19 checked line by line: "every suite under `scripts/tests/`" = the 12 `*.test.sh` files are exactly the 12 `Makefile` `script-test` lines; "including those no other workflow runs: gitleaks-scan, hook-check, inspect and dashboard-check" = true per `git grep` at 5f4df4f; "separate workflow, also on every push to `main`" = the `on:` block; "Not a required check until an admin adds it" = true today. `scripts/claims-check.sh` in the checkout at 5f4df4f: `24 claim(s), 0 failing`, exit 0 | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | no | every checkable sentence links a commit, run, issue or the decision comment; the one local result ("`make script-test` passes locally on `main`'s suites") carries `(no link: a local run, recorded in the work item; ...)` with a judgeable reason, and the head's `script-test` run supersedes it |

## Known failure classes (K1-K5)

| Class | Hit? | Notes |
|---|---|---|
| K1 fail closed | no | the job runs `make script-test`; any suite's non-zero exit fails make and the step (red run shows it) |
| K2 `make` inherits `MAKEFLAGS` | no | the workflow sets no `env:`, reads no repo or org variable, and GitHub's `pull_request` event gives the caller no way to inject environment into the job; the runner image does not set `MAKEFLAGS`. The only way to pass `n` or `i` would be editing the workflow file itself, which shows in the diff. The suites do run a nested make (`scripts/tests/branch-name-check.test.sh:63`), which inherits the outer make's flags, but with nothing setting them the outer make is clean. Hardening the step is listed under Raise the bar |
| K3 a failed step stops what follows | no | single step; make stops at the first failing recipe line |
| K4 check after the thing exists | no | checkout precedes the step |
| K5 `$()` in values passed to make | no | no values passed to make |

## Public-artifact check

- PR body (`gh pr view 120 --json body`): `scripts/public-artifact-check.sh` with the operator's deny file: `clean (1 input(s), 17 patterns)`.
- Tracker comment written for the work item (issuecomment-7453034157): `clean (1 input(s), 17 patterns)`.
- PR title `ci: CI runs make script-test on every pull request (#52)` and an assignee are present; `pr-body-check`, `pr-title-check` and `assignee-check` pass on the head.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | The context packet `docs/work/52/context.md` still carries two template placeholders: the header's "Read against: `main` @ `<sha>`" and the "<One or two lines: the scope ...>" summary. Section 2 names 6a8af74, so the reading commit is recoverable | `docs/work/52/context.md` header | fix in the work item, not the PR |
| N2 | nice-to-have | The CI/CD list's lead-in says "All stages must pass before merge", while items 19 (and the `claims-check` note) say the job is not required yet. Item 19 qualifies itself, so the text is true; the lead-in could say "required stages" once someone revisits the list | `CONTRIBUTING.md` "Pull Request Checks" | optional |

No critical or important findings.

## Raise the bar (not blocking)

- K2 belt and braces: `run: env -u MAKEFLAGS -u MFLAGS -u GNUMAKEFLAGS make script-test` would make the job immune to a future `env:` block or runner image setting `MAKEFLAGS`. No other workflow in the repo does this today, so it belongs in a repo-wide change rather than this PR.
- `make script-test` stops at the first failing suite: in the red run, suites 5-12 never ran, so one broken suite hides others. A loop that runs every suite and fails at the end (or `make -k` with one target per suite) would report all failures in one run.
- The `Makefile` help line for `script-test` (line 395) lists eight suite families and omits govulncheck, tmp, mktemp-check and claims-check. Pre-existing, out of this PR's scope.

## Gate

- [ ] `review.md` committed on the PR head (the reviewer does not commit; the orchestrator does)
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (`CONTRIBUTING.md` item 19; `claims-check` 0 failing)
- [x] Head green before this commit: https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47618505400 (`script-test`) and every other check on PR #120

**Verdict: PASS.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #120 against #52. |
