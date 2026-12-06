---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#103
created: 2026-12-06
---

# Work item 103: review against the ticket

**Spec source:** `docs/work/103/spec.md` and `docs/work/103/context.md` (spec template v0.1); issue #103, Alexis's decision https://github.com/ae-lexs/realtime-messaging-platform/issues/103#issuecomment-7459952754 and review attempt 1's findings https://github.com/ae-lexs/realtime-messaging-platform/issues/103#issuecomment-7460093143. **Diff:** PR #124, `main...ec71ea85d0f0a2151bc4cf16f48d37434ddb8673`.
**Reviewer:** Claude (fresh-context agent), 2026-12-06, context given: spec, context packet, issue and its comments, attempt 1's `review.md` and the diff; repo files at the PR head read to verify claims. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Present: Problem, Context, Proposed solution, Decision, Test plan, Measurement plan, Definition of done, rollback criteria, Changelog. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | §7.3 content, the deferral sentence and "no follow-up issues" cite issuecomment-7459952754 (read with `gh api`; it says exactly that). Appetite decided by the agent, stated. None open. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Item 1 and row D, both pre-merge, both name `docs/adr/ADR-013.md`. |

**Grade:** usable. The gaps attempt 1 found are unchanged in the spec itself: the context packet's genealogy (§2) still says "no image or infrastructure scanner in the repo", and row D still names only ADR-013, not `CONTRIBUTING.md`. The PR covers both regardless (F1 and F2 of attempt 1 are resolved in the diff), so this is recorded as N2, not a blocker.

## Diff stat

`git diff --stat origin/main...ec71ea8`: 3 files, 126 insertions, 5 deletions. Three commits: `ed51e23` (attempt 1's amendment), `d7ba852` (attempt 1's `review.md`), `ec71ea8` (attempt 2's fix: `CONTRIBUTING.md` 1 line, `docs/adr/ADR-013.md` 8 insertions, 6 deletions). Without `docs/work/`: 2 files, 21 insertions, 5 deletions.

| Area | Files | Inside the predicted set? |
|---|---|---|
| ADR | `docs/adr/ADR-013.md` | yes |
| Docs | `CONTRIBUTING.md` | yes, as attempt 1's F2 required (not yet in the spec's row D, N2) |
| Work record | `docs/work/103/review.md` | yes (attempt 1's review; this file replaces it) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| n/a | Documentation-only change; the spec's test plan is CI checks and a link check, no red test. | n/a |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| Header `Amended` line: v1.1, govulncheck only on Go code in CI; trivy IaC misconfiguration scan in `Terraform Validate`; four scanners struck; image scanning deferred; security change | `docs/adr/ADR-013.md` line 5; each part checked in the rows below | holds |
| §7.3 opening: "None of the scanners in this table exists in this repo, and the substrate is GCP (ADR-021)" | no `.github/dependabot.yml`, no `.snyk`; no match for dependabot, snyk, renovate, ECR or Inspector scanning in `.github/`, `scripts/`, `Makefile`; `docs/adr/ADR-021.md` header (GCP substrate) | holds; attempt 1's N1 ("in this repo") applied |
| Dependencies: govulncheck only, on the Go code; job `govulncheck` in `.github/workflows/govulncheck.yaml` runs `make govulncheck` on every PR, every push to `main` and weekly | `govulncheck.yaml`: job id and name `govulncheck`, step `make govulncheck`, `pull_request: branches: [main]`, `push: branches: [main]`, `cron: '17 6 * * 1'` | holds |
| Fails on a called known vulnerability unless a waiver for a finding with no tagged fix allows it | `scripts/govulncheck_check.py`; `CONTRIBUTING.md` "Waivers" | holds |
| "No other dependency scanner runs" | the 11 workflows in `.github/workflows/` and `Makefile`: trivy is the only other scanner and runs `config` only; gosec (golangci-lint) is static analysis of RMP's own code, gitleaks scans for secrets; neither scans dependencies | holds |
| IaC: the `Terraform Validate` job in `ci.yaml` runs a trivy config scan of `terraform/` on PRs and pushes to `main` that change `terraform/`, failing on HIGH or CRITICAL | `.github/workflows/ci.yaml:258-306`: job `terraform`, name `Terraform Validate`; `on: pull_request/push branches [main]`; step `Run trivy security scan` (line 300) gated by `dorny/paths-filter` on `terraform/**`; `scan-type: 'config'`, `scan-ref: 'terraform/'`, `severity: 'HIGH,CRITICAL'`, `exit-code: '1'` | holds |
| `make terraform-security` runs a trivy config scan of `terraform/` locally at the same threshold | `Makefile:231-233`: `$(TRIVY_IMAGE) config --severity HIGH,CRITICAL --exit-code 1 /terraform`, mounting `terraform/` | holds |
| "It checks the Terraform code for misconfigurations; it is not a dependency scan" | `scan-type: 'config'` | holds |
| Container images: not scanned; image scanning (e.g. GCP Artifact Registry vulnerability scanning) considered and deferred, code only for now | `ci.yaml` `docker` job builds with `push: false` and scans nothing; no image scanner anywhere; sentence matches the decision | holds; attempt 1's F1 resolved |
| v1.0 table kept, struck through (R6) | §7.3 rows and the old bold label wrapped in `~~` | holds |
| Changelog v1.1: content as above; "two of them AWS services" (ECR scanning, AWS Inspector); no follow-up issue filed; Reason, Evidence (decision URL, #94, missing configs, `ci.yaml` `Terraform Validate` step `Run trivy security scan`), Security change: yes; v1.0 Accepted 2026-01-31 | `docs/adr/ADR-013.md` lines 1554-1559; issue #103 comments show no follow-up filed; ADR `Date: 2026-01-31` | holds |
| `CONTRIBUTING.md` govulncheck section: §7.3 (v1.1, #103) names govulncheck as the only dependency scanner, on the Go code; trivy scans Terraform for misconfigurations in CI's `Terraform Validate` job; container images not scanned (considered and deferred) | `CONTRIBUTING.md:599`, matching the amended §7.3 | holds; attempt 1's F2 resolved |
| PR body: `govulncheck.yaml` is the only workflow scanning dependencies; trivy runs only in `ci.yaml`'s `Terraform Validate` job, `scan-type: 'config'` on `terraform/` | workflows at the head | holds |
| PR body Trade-offs: images unscanned, only the Terraform code gets a misconfiguration scan | no hadolint, kubeconform, kube-linter, checkov, kics, tfsec or conftest in `.github/`, `scripts/`, `Makefile`, `docker/`, `k8s/` | holds |
| PR body How Tested: `adr-amendment-check` passed; `make claims-check` 23 claims, 0 failing | re-run below, same output; `claims-check` is a `Makefile` target (line 48) | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | §7.3 amended, v1.1, Changelog | diff of `docs/adr/ADR-013.md`; `scripts/adr-amendment-check.sh origin/main HEAD`: `passed (1 ADR(s))`; CI `adr-amendment` pass (run 47669008468) | yes |
| D | Documents: ADR-013 §7.3 (and `CONTRIBUTING.md`, which attempt 1 found it must match) | both updated; every sentence checked above against `govulncheck.yaml`, `ci.yaml`, `Makefile` | yes |

## Checks run

| Check | Result |
|---|---|
| `scripts/adr-amendment-check.sh origin/main HEAD` (R1-R6) | `ok docs/adr/ADR-013.md`, passed. Manual read: new row `\| v1.1 \| 2026-12-06 \|`; Reason, Evidence (URL, #94, file references), Security change: yes; v1.1 > v1.0; v1.1 in the `Amended` line; `(v1.1` markers in the body; every removed line reappears struck through. |
| `scripts/claims-check.sh` at the head | 23 claims, 0 failing |
| `scripts/pr-body-check.sh` on the PR body | PASS, 2 `(no link: …)` escapes (a local `claims-check` run; the local link check) |
| `public-artifact-check.sh` on the PR body | clean (1 input, 17 patterns) |
| `public-artifact-check.sh` on #103's body and its three comments | clean (4 inputs, 17 patterns) |
| URLs in the diff and the PR body (`curl -L`) | all 13 distinct URLs HTTP 200 |
| Relative links | from ADR-013: `ADR-021.md`, `../../.github/workflows/govulncheck.yaml`, `../../.github/workflows/ci.yaml#L300` (the `Run trivy security scan` step), `../../CONTRIBUTING.md#govulncheck`; from CONTRIBUTING: `docs/adr/ADR-013.md#73-dependency-security`; all files exist at the head |
| Anchors | `#73-dependency-security` (ADR-013 line 1252), `#changelog` (line 1554, the only `## Changelog`), `#govulncheck` (CONTRIBUTING line 574), `#L300` (trivy step), `#issuecomment-7459952754` and `#issuecomment-7460093143` (exist via the API) |
| CI `gh pr checks 124` | all 22 checks pass on `ec71ea8` |
| K1-K5 (hooks-and-checks) | not applicable: no script, hook or make target changed |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no code in the diff |
| L2 A PR claim without a link to its source | no | every claim item links a SHA-pinned file, the decision, the F1/F2 comment, #94, #103 or the checks page, or carries a `(no link: …)` escape with a reason; each linked claim checked true above |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | §7.3's new heading reads "What scans the project today (v1.1)" and lists three things (dependencies, IaC, images). Two other scanners run on every PR and are not listed: gitleaks (secrets, `.github/workflows/gitleaks.yaml`) and gosec via golangci-lint (`.golangci.yml`, static analysis of RMP code). No sentence is false, and the section is Dependency Security, but the heading reads as exhaustive. The spec's wording, "What scans dependencies today", or adding "(secret and static-analysis scanning are outside this section)", would scope it. | ADR-013 line 1262; `.github/workflows/gitleaks.yaml`; `.golangci.yml:23` | Optional. |
| N2 | nice-to-have | The spec's row D and the context packet's §2 still reflect the pre-attempt-1 view (row D names only ADR-013; §2 says no infrastructure scanner exists). Attempt 1's fix column asked to add `CONTRIBUTING.md` to row D. The PR is correct; the work record is not. | `docs/work/103/spec.md` row D; `docs/work/103/context.md` §2 | Update the spec and context packet when the work record is next touched. |

Attempt 1's findings: **F1** resolved (§7.3 no longer says nothing scans the infrastructure; it states the three required things, the trivy job named and linked to `ci.yaml#L300`). **F2** resolved (`CONTRIBUTING.md:599` matches the amended §7.3). **N1** applied ("in this repo").

## Raise the bar (not blocking)

- ADR-013 still describes the AWS substrate outside §7.3 (out of scope per the spec and the PR's Trade-offs). A future pass could note in the header that ADR-021 supersedes its substrate assumptions.
- The trivy step in `ci.yaml` (`trivy-action@v0.36.0`) and `make terraform-security` (`aquasec/trivy:0.59.1`) pin trivy separately, outside `versions.env`; the "same threshold" holds, the same scanner version is not guaranteed.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [x] Public-artifact check passes on the PR body and #103's tracker comments
- [x] ADR amendment check passes on the PR's diff
- [ ] Head still green after this commit: pending

**Verdict: PASS.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #124 against #103, head `ed51e23`: FAIL on F1 (infrastructure scan claim contradicts the trivy config scan in CI) and F2 (CONTRIBUTING still says §7.3 names the four scanners). |
| 2026-12-06 | Review attempt 2 of PR #124 against #103, head `ec71ea8`: PASS. F1, F2 resolved, attempt 1's N1 applied; two nice-to-haves (N1 heading scope, N2 spec row D and context §2 stale). |
