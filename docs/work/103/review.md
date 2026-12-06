---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#103
created: 2026-12-06
---

# Work item 103: review against the ticket

**Spec source:** `docs/work/103/spec.md` and `docs/work/103/context.md` (spec template v0.1); issue #103 and Alexis's decision, https://github.com/ae-lexs/realtime-messaging-platform/issues/103#issuecomment-7459952754. **Diff:** PR #124, `main...ed51e235bacfafb18c5458c0fd0f1533140106f4`.
**Reviewer:** Claude (fresh-context agent), 2026-12-06, context given: spec, context packet, issue and diff only; repo files at the PR head read to verify claims. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Present: Problem, Context, Proposed solution, Decision, Test plan, Measurement plan, Definition of done, rollback criteria, Changelog. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | §7.3 content, the deferral sentence and "no follow-up issues" cite issuecomment-7459952754 (read with `gh api`; it says exactly that). Appetite decided by the agent, stated. None open. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Item 1 and row D, both pre-merge, both name `docs/adr/ADR-013.md`. |

**Grade:** usable with the gaps below. The context packet's genealogy (§2) says "no image or infrastructure scanner in the repo"; it missed the trivy config scan of `terraform/` in `.github/workflows/ci.yaml`, and the Documents row missed `CONTRIBUTING.md`, whose govulncheck section points at #103 (F1, F2).

## Diff stat

`git diff --stat origin/main...ed51e23`: 1 file, 18 insertions, 4 deletions. One commit, `ed51e23`.

| Area | Files | Inside the predicted set? |
|---|---|---|
| ADR | `docs/adr/ADR-013.md` | yes |
| Docs | `CONTRIBUTING.md` | not in the diff; its line 599 becomes false on merge (F2) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| n/a | Documentation-only change; the spec's test plan is CI checks and a link check, no red test. | n/a |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| §7.3 says govulncheck only, on the Go code, in CI | `docs/adr/ADR-013.md` §7.3, "What scans dependencies today (v1.1)" | holds |
| Job named correctly | `.github/workflows/govulncheck.yaml`: job id `govulncheck`, name `govulncheck`, step `make govulncheck` | holds |
| Triggers: every PR, every push to `main`, weekly | same file: `pull_request: branches: [main]`, `push: branches: [main]`, `schedule: cron '17 6 * * 1'` | holds (PRs targeting `main`, which is every PR in this repo) |
| Waiver sentence: fails on a called known vulnerability unless a waiver for a finding with no tagged fix allows it | `scripts/govulncheck_check.py` docstring and lines 184-207 (tagged fix refused, expired and unused waivers fail); `CONTRIBUTING.md` "Waivers" | holds |
| No Dependabot or Snyk config exists | no `.github/dependabot.yml`, no `.snyk`, no match for dependabot/snyk/renovate anywhere in `.github/`, `scripts/`, `Makefile` at the head | holds |
| Dependabot, Snyk, ECR scanning, AWS Inspector no longer current claims; v1.0 table kept struck through (R6) | §7.3 table rows wrapped in `~~` | holds |
| One sentence: container/image scanning (e.g. GCP Artifact Registry vulnerability scanning) considered and deferred, code only for now | §7.3, last paragraph | holds, verbatim to the decision |
| No follow-up issues | Changelog v1.1 says none filed; issue #103 comments show none | holds |
| "Nothing scans the container images or the infrastructure" (added by the diff, not in the decision) | `.github/workflows/ci.yaml:300-306`, job `Terraform Validate`: `aquasecurity/trivy-action` with `scan-type: 'config'`, `scan-ref: 'terraform/'`, `severity: 'HIGH,CRITICAL'`, `exit-code: '1'`; also `make terraform-security` | does not hold for the infrastructure half (F1) |
| Header `Amended` line with v1.1; Changelog v1.1 (Reason, Evidence, Security change: yes) and v1.0 | `docs/adr/ADR-013.md` lines 5 and 1552-1557 | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | §7.3 amended, v1.1, Changelog | diff of `docs/adr/ADR-013.md`; `scripts/adr-amendment-check.sh origin/main ed51e23`: `passed (1 ADR(s))`; CI `adr-amendment` pass (run 47667988437) | yes, except the sentence in F1 |
| D | Documents: ADR-013 §7.3 | updated; one sentence contradicts `ci.yaml` (F1). `CONTRIBUTING.md:599` contradicts the amended ADR (F2) | no |

## Checks run

| Check | Result |
|---|---|
| `scripts/adr-amendment-check.sh origin/main ed51e23` (R1-R6) | `ok docs/adr/ADR-013.md`, passed. Manual R1-R6 read: new row `\| v1.1 \| 2026-12-06 \|`; Reason, Evidence (URL, #94, #103), Security change: yes; v1.1 > v1.0; v1.1 in the `Amended` line; `(v1.1` markers in the body; every removed line reappears struck through. |
| `scripts/claims-check.sh` at the head | 23 claims, 0 failing |
| `scripts/pr-body-check.sh` on the PR body | PASS, 2 `(no link: …)` escapes |
| `public-artifact-check.sh` on the PR body, #103's body and both #103 comments | clean (17 patterns) |
| Links in the ADR diff and the PR body (`curl -L`) | all 11 URLs HTTP 200; relative ADR links (`ADR-021.md`, `../../.github/workflows/govulncheck.yaml`, `../../CONTRIBUTING.md#govulncheck`) resolve to files at the head |
| Anchors | `#73-dependency-security` (ADR-013 line 1252), `#changelog` (line 1552, the only one), `#govulncheck` (CONTRIBUTING line 574), `#issuecomment-7459952754` (exists via the API) |
| CI `gh pr checks 124` | all 22 checks pass |
| K1-K5 (hooks-and-checks) | not applicable: no script, hook or make target changed |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no code in the diff |
| L2 A PR claim without a link to its source | no | every claim item links or carries a `(no link: …)` escape with a reason; one linked claim is inaccurate (F1, "Images and infrastructure stay unscanned") |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | §7.3 now states "Nothing scans the container images or the infrastructure." The infrastructure half is false: CI's `Terraform Validate` job runs a trivy config scan over `terraform/` that fails on HIGH or CRITICAL findings (and `make terraform-security` runs it locally). It is a misconfiguration scan, not a dependency scan, so "govulncheck only" for dependencies still holds, but the sentence as written misstates what runs in a security ADR, which is the spec's own rollback trigger. The sentence is also beyond the decision, which covers only container and image scanning. The PR body's trade-off "Images and infrastructure stay unscanned" repeats it. | `.github/workflows/ci.yaml:300-306`; `Makefile:230-233`; ADR-013 §7.3 at `ed51e23`; decision issuecomment-7459952754 | Back to execute: say that nothing scans the container images, and either drop "or the infrastructure" or say that the Terraform code gets a trivy misconfiguration scan in the `Terraform Validate` job, which is not a dependency scan. Mirror the change in the Changelog row if it is touched, and in the PR body's Trade-offs. |
| F2 | important | `CONTRIBUTING.md:599` says "ADR-013 §7.3 still names Dependabot, Snyk, ECR scanning and AWS Inspector; #103 brings it up to date (#94, D6)." On merge that is false, and the amended §7.3 links straight to this section (`CONTRIBUTING.md#govulncheck`), so the two documents contradict each other. A document not updated. | `CONTRIBUTING.md:599` at `ed51e23`; ADR-013 §7.3 link | Back to execute: replace the sentence with one stating that ADR-013 §7.3 (v1.1, #103) names govulncheck as the only dependency scanner, or drop it. |
| N1 | nice-to-have | §7.3 opens "None of the scanners in this table exists". Accurate, but the struck-through cells already show it, and with F1 in mind "in this repo" would make the scope plain. | ADR-013 line 1254 | Optional. |

## Raise the bar (not blocking)

- ADR-013 still describes the AWS substrate outside §7.3 (out of scope per the spec and the PR's Trade-offs). A future pass could note in the header that ADR-021 supersedes its substrate assumptions.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (F1, F2 open)
- [ ] Every document in the definition of done updated and matching the code (F1)
- [ ] Head still green after this commit: pending

**Verdict: FAIL.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #124 against #103, head `ed51e23`: FAIL on F1 (infrastructure scan claim contradicts the trivy config scan in CI) and F2 (CONTRIBUTING still says §7.3 names the four scanners). |
