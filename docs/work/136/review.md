---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#136
created: 2026-12-11
---

# Work item 136: review against the ticket (attempt 2, fresh context)

**Spec source:** issue #136, with the decision and the standing rule in [comment 7608095324](https://github.com/ae-lexs/realtime-messaging-platform/issues/136#issuecomment-7608095324). **Diff:** PR #137, `main...62ce2d2` (merge base `ffdb080`, which is `origin/main` and the remote `main`: the branch is up to date and not stacked).
**Reviewer:** fresh-context Claude subagent, 2026-12-11. Given the spec, the diff, the current PR body and the factory review rules (`stages/review.md`, `standards/review-lenses.md`). It re-derived every check below itself: the Go module proxy `.mod` files, the CI logs of the red and green `govulncheck` jobs, the module sets of `go.sum`, the ADR and public-artifact checks. It used attempt 1 only to know which findings to re-test. **Attempt:** 2

**Verdict:** PASS

The diff is correct and within the standing rule. Attempt 1's F1 and F2 are fixed in the PR body. No critical or important finding is open. Three nice-to-haves are listed below. All 21 required checks are green on the head.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present | The issue has Problem, Decision, Status and Links. It has no separate definition-of-done, test-plan or measurement section. They follow from the Problem ("no pull request can merge until the module is upgraded") and the decision (upgrade to v0.64.0, merge under the merge rules). |
| Decision: every concern answered by Alexis | Yes. Option (a), plus the standing rule (an agent may bump an existing dependency to a govulncheck-published fixed version; new dependencies, major-version jumps and Go toolchain upgrades go to Alexis), and the stop condition "if the upgrade needs a Go toolchain bump or pulls in a new module, the agent stops". No `needs-human-approval` is left. |
| Definition of done, Documents row | Neither is explicit. Implied DoD: x/net v0.64.0 on `main`, with required checks green. No document is named and none is needed for a module bump. |

**Grade:** usable. The missing explicit DoD is N1 below.

## Diff stat

`git diff --stat origin/main...HEAD`: `go.mod` (5+/5-), `go.sum` (10+/10-). One commit, `62ce2d2`.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Module files | `go.mod`, `go.sum` | yes. Nothing else changes (`gh pr view 137 --json files`). |

## Red-first proof

| Red commit | Failing output | Precedes the implementation? |
|---|---|---|
| none (by design) | [govulncheck job 149676100471](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48693926924/job/149676100471): `FAIL: 2 called vulnerabilities not waived`, GO-2026-7051 (from `internal/events.Inspect`) and GO-2026-7052 (from `cmd/chatmgmt.main`), both `golang.org/x/net@v0.62.0 (fixed in v0.64.0)`; `govulncheck v1.10.0, go1.26.12, DB 2026-12-10T21:46:02Z`. The run's head is `9aadada` merged into `ffdb080`. `git diff ffdb080 9aadada -- go.mod go.sum` is empty, so it scanned `main`'s dependency set. | n/a. No repo test can go red on a vulnerability-database entry; the failing required job is the red proof, and the PR body links it. |

## Claims checked against the diff

| Ticket / rule claim | Where it holds | Result |
|---|---|---|
| `golang.org/x/net` goes to v0.64.0 | `go.mod` L62 `golang.org/x/net v0.64.0 // indirect`; `go.sum` has both v0.64.0 hashes; the v0.62.0 lines are gone | holds |
| Bump of an *existing* dependency to the govulncheck-published fixed version | x/net was in `go.mod` at v0.62.0 on `main`. The red job names `fixed in v0.64.0` for both advisories | holds |
| No new module (standing rule, decision stop condition) | `diff` of the sorted first-column module sets of `go.sum` on `origin/main` and `HEAD`: identical | holds |
| No major-version jump | Five bumps, all within v0, no module-path change: x/net v0.62.0→v0.64.0, x/crypto v0.58.0→v0.60.0, x/sync v0.24.0→v0.25.0, x/sys v0.49.0→v0.50.0, x/text v0.43.0→v0.44.0 | holds |
| No Go toolchain upgrade | `go 1.26.0` at `go.mod` L3 on both sides; no `toolchain` line; no `go` directive line in the diff. x/net v0.64.0 itself declares `go 1.26.0` ([proxy .mod](https://proxy.golang.org/golang.org/x/net/@v/v0.64.0.mod)) | holds |
| The four companion bumps are forced, at the minimum | [x/net v0.64.0 .mod](https://proxy.golang.org/golang.org/x/net/@v/v0.64.0.mod) requires crypto v0.60.0, sys v0.50.0, term v0.48.0, text v0.44.0. [x/text v0.44.0 .mod](https://proxy.golang.org/golang.org/x/text/@v/v0.44.0.mod) requires sync v0.25.0. Each new version equals the required minimum, nothing higher | holds |
| Green after the bump | [govulncheck job 149706706293](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48702911139/job/149706706293) on the merge of `62ce2d2` into `ffdb080`: `govulncheck v1.10.0, go1.26.12, DB 2026-12-10T21:46:02Z` then `PASS (0 called vulnerabilities not waived, 0 waived)`. Same DB and Go as the red run | holds |
| `scripts/govulncheck.sh` floats on Go 1.26 | L17-L30: the comment on the floating image and `GO_IMAGE="golang:1.26-bookworm"` | holds |

## Attempt 1's findings, re-tested

| # | Attempt 1 finding | Now | Result |
|---|---|---|---|
| F1 | x/sync's bump credited to x/net | **What**, bullet 1: crypto, sys and text are tied to x/net v0.64.0's `go.mod`; "x/text v0.44.0 in turn requires `golang.org/x/sync` v0.25.0", linked to the x/text v0.44.0 `.mod`. **Trade-offs**, bullet 1: the same split, both `.mod` files linked. Both match the proxy files above | fixed, both places |
| F2 | unlinked stdlib-findings claim | **How Tested**, bullet 3 now carries `(no link: two local runs of make govulncheck, before and after the pull, reproducible with the commands; …)` and points at CI's head run, whose log shows go1.26.12 and a PASS with no findings | fixed (see N2 for a stronger form) |

## PR body, claim by claim (L2, fresh pass)

| Section | Claim | Source | Result |
|---|---|---|---|
| What | x/net v0.62.0 → v0.64.0; the go.mod/go.sum changes | #136, pinned `go.mod`/`go.sum` links at `62ce2d2` | linked, correct |
| What | companion bumps and why | both proxy `.mod` links | linked, correct |
| What | no new module, no major change, `go` stays `1.26.0` | `go.mod` L3 at `62ce2d2` | linked; the "no new module" half is checkable from the go.sum diff |
| Why | govulncheck fails since DB 2026-12-10T21:46:02Z, two advisories, called, fixed in v0.64.0 | #136, the failing job | linked, matches the job log |
| Why | blocks PR #133 and PR #135 | #136 (Effect) | linked |
| Why | decision (a) and the standing rule | comment 7608095324 | linked, matches |
| How Tested | red | failing job | linked |
| How Tested | green local run, go1.26.12, DB, PASS line | `(no link: …)` + CI checks | escape used with a reason; CI log confirms the same text |
| How Tested | stale-image stdlib findings | `(no link: …)` + CI checks + `govulncheck.sh` L17-L30 | escape used with a reason (N2) |
| How Tested | `go build`, `make test` pass | `(no link: …)` + CI checks; Build and Unit Tests pass on the head | ok |
| Trade-offs | companion bumps can't stay | both `.mod` links | linked, correct under minimum version selection |
| Trade-offs | no red commit | #136 | linked (N3) |
| Rollout | DoD, measurement, flag, rollback | #136; factory `stages/review.md` | linked (N1) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | x/net v0.64.0 in the diff | `go.mod` L62 | yes |
| 2 | Every required check green on the head | `gh pr checks 137 --required`: 21 of 21 `pass`, including govulncheck, Unit Tests, Build, Go Lint, the four Docker builds, claims-check, pr-body-check, pr-title-check (re-run after the body edit), gitleaks, adr-amendment, script-test, shared-scripts. `mergeStateStatus`: `CLEAN` | yes |
| D | Documents | none named; none needed | n/a |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go source changes |
| L2 A PR claim without a link to its source | no | every checkable claim links its source or carries `(no link: reason)`; see the table above |
| Public-artifact check | no | `scripts/public-artifact-check.sh` with `PUBLIC_ARTIFACT_DENY_FILE` from `scripts/factory-config.sh env`, on the PR body, the #136 body and both #136 comments: `clean (4 input(s), 17 patterns)`. PR #137 has no comments |
| ADR amendment | no | `scripts/adr-amendment-check.sh origin/main HEAD`: "no ADR changed"; the `adr-amendment` check passes on the head |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have (spec) | #136 has no explicit definition-of-done or measurement line. The PR body's **Rollout** cites its DoD ("every required check green on the head and on the merge commit") and measurement ("2 to 0") to #136. Neither appears in #136 as written; they follow from its Problem and from the merge rules its decision comment links. | #136 body; comment 7608095324 | Optional: add a one-line DoD to #136, or cite the checks-green half to factory `stages/review.md` (Agent merge). |
| N2 | nice-to-have (L2, stronger form) | **How Tested** bullet 3: "fixed in go1.26.12" could link the Go release history entry for go1.26.12 instead of relying only on the local-run escape. The escape is valid; the link would let a reader check the "five stdlib findings" side without rerunning a stale image. | PR body | Optional. |
| N3 | nice-to-have (wording) | **Trade-offs** bullet 2: "the red proof is the failing required job above, as #136 records". #136 records the failing job; it does not state the "no test can fail for a vulnerability-database entry" rationale. The claim is still true and the job is linked. | #136 body | Optional rewording. |

No critical or important findings. Every instance found in this pass is listed.

## Raise the bar (not blocking)

- The standing rule speaks of bumping "an existing dependency to a govulncheck-published fixed version". The four companion bumps are not themselves flagged by govulncheck; they are forced by x/net v0.64.0's (and x/text v0.44.0's) minimum requirements. `golang.org/x/sync` is a **direct** dependency (`go.mod` L27, no `// indirect`). The decision comment's stop conditions (toolchain, new module) are not triggered and the PR discloses all four, so this is within the decision. The factory rules-doc issue (ae-lexs/ai-software-factory#161) could say explicitly that forced minor bumps of existing modules are covered.
- `go.mod` gains no `golang.org/x/term` line although x/net and x/crypto require it. That is correct under module-graph pruning (no RMP package imports it).

## Gate

- [ ] `review.md` committed on the PR head (the reviewer is read-only; the orchestrator commits this file)
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (none named)
- [x] Public-artifact check passes on the PR body and the work item's tracker comments
- [x] ADR amendment check passes
- [x] Head green: 21/21 required checks `pass` at review time; re-confirm after `review.md` is committed

## Changelog

| Date | Change |
|---|---|
| 2026-12-11 | Review attempt 2 of PR #137 against #136 (fresh context): PASS. Attempt 1's F1 and F2 fixed in the PR body; diff unchanged and within the standing rule; 21/21 required checks green; three nice-to-haves (N1-N3). |
