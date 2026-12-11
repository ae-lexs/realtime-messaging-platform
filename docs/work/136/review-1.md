---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#136
created: 2026-12-11
---

# Work item 136: review against the ticket (attempt 1, fresh context)

**Spec source:** issue #136, with the decision and standing rule in [comment 7608095324](https://github.com/ae-lexs/realtime-messaging-platform/issues/136#issuecomment-7608095324). **Diff:** PR #137, `main...62ce2d2` (merge base `ffdb080`, which is `origin/main`: the branch is up to date).
**Reviewer:** fresh-context Claude subagent, 2026-12-11, given the spec, the diff, the PR body and the factory review rules (`stages/review.md`, `standards/review-lenses.md`). It also read the Go module proxy's `.mod` files for the bumped `golang.org/x` modules and PR #133's red run. **Attempt:** 1

**Verdict:** FAIL

The diff itself is correct and within the standing rule. Two important findings are in the PR body only (lens L2). They can be fixed by editing the body, with no new commit (`stages/review.md`, On fail, exception); a fresh re-check of the edited body then follows.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present | The issue has Problem, Decision, Status and Links. It has no separate test plan, measurement plan or definition-of-done section. The PR body cites the definition of done and the measurement (2 called findings to 0) back to #136. They can be read from the Problem ("no pull request can merge until the module is upgraded") and the decision text, but the ticket does not state them. |
| Decision section: every concern answered by Alexis | Yes: option (a), plus the standing rule (agent may bump an existing dependency to a govulncheck-published fixed version; new dependencies, major-version jumps and Go toolchain upgrades are excluded), recorded in comment 7608095324. No `needs-human-approval` is left. |
| Definition of done: items tagged, Documents row present | No explicit DoD and no Documents row. For a one-module security bump, the implied DoD is: x/net v0.64.0 on `main`, required checks green. No document is named. |

**Grade:** usable with the gaps above. The missing explicit DoD/test-plan sections are nice-to-have (N1); the decision leaves no doubt about scope.

## Diff stat

`git diff --stat origin/main...HEAD`: `go.mod` (5+/5-), `go.sum` (10+/10-). One commit, `62ce2d2`.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Module files | `go.mod`, `go.sum` | yes. Nothing else changes. |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none (by design) | [govulncheck run 48693926924](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48693926924/job/149676100471): `failure`, head `9aadada` (PR #133). `git diff ffdb080 9aadada -- go.mod go.sum` is empty, so the failing run scanned `main`'s dependency set. | n/a. No repo test can go red on a vulnerability-database entry. The required job is the red proof, and the PR body links it. |

## Claims checked against the diff

| Ticket / rule claim | Where it holds | Result |
|---|---|---|
| `golang.org/x/net` goes to v0.64.0 | `go.mod` L62: `golang.org/x/net v0.64.0 // indirect`; `go.sum` has the v0.64.0 `h1:` and `/go.mod` hashes; the v0.62.0 lines are gone | holds |
| Only `go.mod`/`go.sum` change | `gh pr view 137 --json files`: those two files only | holds |
| No new module (standing rule) | The sorted first-column module sets of `go.sum` on `origin/main` and `HEAD` are identical (`diff` empty). The sets of module paths in the `go.mod` require blocks are identical too | holds |
| No major-version jump (standing rule) | All five changes are minor bumps within v0: x/net v0.62.0→v0.64.0, x/crypto v0.58.0→v0.60.0, x/sync v0.24.0→v0.25.0, x/sys v0.49.0→v0.50.0, x/text v0.43.0→v0.44.0. No module path changes (no `/vN` suffix) | holds |
| No Go toolchain upgrade (standing rule) | `go 1.26.0` at `go.mod` L3 on both sides; there is no `toolchain` line on either side (`grep -c toolchain` = 0). The x/net v0.64.0 module itself declares `go 1.26.0` ([proxy .mod](https://proxy.golang.org/golang.org/x/net/@v/v0.64.0.mod)) | holds |
| Bumping an *existing* dependency to the govulncheck-published fixed version | x/net was already in `go.mod` (`// indirect`) at v0.62.0. v0.64.0 is the fixed version #136 records | holds |
| The four companion bumps are forced, not opportunistic | x/net v0.64.0 requires crypto v0.60.0, sys v0.50.0, text v0.44.0 ([.mod](https://proxy.golang.org/golang.org/x/net/@v/v0.64.0.mod)). x/text v0.44.0 requires sync v0.25.0 ([.mod](https://proxy.golang.org/golang.org/x/text/@v/v0.44.0.mod)). Every bump is the minimum-version-selection result, nothing higher | holds (but see F1 on how the PR body attributes x/sync) |
| The red job ran on `main`'s dependency set | see Red-first proof | holds |
| `scripts/govulncheck.sh` floats on Go 1.26 | `scripts/govulncheck.sh` L17-L30: `GO_IMAGE="golang:1.26-bookworm"` and the comment on the floating image | holds |
| Decision comment link resolves | `gh api .../issues/comments/7608095324`: exists, `html_url` matches the PR body's link | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | x/net v0.64.0 in the diff | `go.mod` L62 | yes |
| 2 | Every required check green on the head | `gh pr checks 137` at review time: several checks passed (adr-amendment, gitleaks, Proto Lint & Breaking, Terraform Validate, Substrate Boundary, assignee-check, shared-scripts). **govulncheck, Unit Tests, Build, Go Lint, the Docker builds, claims-check, pr-body-check and script-test were still pending** | not yet (gate item, below) |
| D | Documents | none named by the ticket; none needed for a module bump | n/a |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code changes |
| L2 A PR claim without a link to its source | **yes** | F1 (two places), F2 (one place) |
| Public-artifact check | no | `scripts/public-artifact-check.sh` (with the configured deny file) on the PR body, the issue body and both #136 comments: `clean (4 input(s), 17 patterns)` |
| ADR amendment | no | no ADR in the diff; the `adr-amendment` check passed on the head |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important (L2: claim not backed by its link, and wrong as stated for one module) | The PR body says x/net v0.64.0 itself declares the new minimums for all four companion modules. That holds for crypto, sys and text, but **not for x/sync**. x/net v0.64.0's `go.mod` does not require x/sync at all. x/sync v0.25.0 comes from **x/text v0.44.0**, which x/net requires. The link given for the claim is the repo's own `go.mod`, which shows the new versions, not why they moved. Two places: (1) **What**, bullet 1: "the minimum versions it requires also move `golang.org/x/crypto` …, `golang.org/x/sync` …, …"; (2) **Trade-offs**, bullet 1: "`go get` raises them to the minimums x/net v0.64.0 declares. Pinning them back is not possible without pinning x/net back ([`go.mod`](…))". The conclusion (no pin-back without pinning x/net) still holds through x/text. | [x/net v0.64.0 .mod](https://proxy.golang.org/golang.org/x/net/@v/v0.64.0.mod) (requires crypto v0.60.0, sys v0.50.0, term v0.48.0, text v0.44.0; no sync). [x/text v0.44.0 .mod](https://proxy.golang.org/golang.org/x/text/@v/v0.44.0.mod) (requires sync v0.25.0) | PR-body edit, no commit. In both places, say crypto/sys/text are x/net v0.64.0's direct requirements and x/sync v0.25.0 comes through x/text v0.44.0. Link the two proxy `.mod` files instead of (or in addition to) the repo `go.mod`. |
| F2 | important (L2: claim with no link and no `(no link: reason)`) | **How Tested**, bullet 3: "A first local run with a stale cached image (go1.26.11) also listed five stdlib findings fixed in go1.26.12; after `docker pull golang:1.26-bookworm` they are gone." The count (five), the versions and "fixed in go1.26.12" are checkable claims. The bullet's only link supports the separate claim that the image floats. | PR #137 body, How Tested | PR-body edit, no commit. Add `(no link: a local run with a stale image, not reproducible from the repo)`, or link the Go 1.26.12 release notes / the advisories, or drop the bullet. |

Every instance found in this pass is listed above. No critical findings. Nothing in the diff (`go.mod`, `go.sum`) is a finding.

## Raise the bar (not blocking)

- **N1 (nice-to-have, spec):** #136 has no explicit definition-of-done, test-plan or measurement section. The PR body cites both back to #136, but the issue only implies them. A one-line DoD in the ticket would let the PR body's "Definition of done … ([#136])" point at text that exists.
- `go.mod` gains no `golang.org/x/term` line even though x/net and x/crypto require it. That is correct under module-graph pruning (no package from it is imported), and the PR does not need to say so. A reviewer who wonders can confirm it with `go mod why -m golang.org/x/term`.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings: F1 and F2 are open (PR-body only)
- [x] Every document in the definition of done updated and matching the code (none named)
- [x] Public-artifact check passes on the PR body and the tracker comments
- [x] ADR amendment check: no ADR in the diff; the `adr-amendment` check passed
- [ ] Head green: required checks were still pending at review time ([checks](https://github.com/ae-lexs/realtime-messaging-platform/pull/137/checks)). Per `stages/review.md` Inputs, review is meant to start on a green head. Confirm that govulncheck and Unit Tests are green before the merge

## Changelog

| Date | Change |
|---|---|
| 2026-12-11 | Review attempt 1 of PR #137 against #136 (fresh context): FAIL on two PR-body L2 findings (F1, F2). The diff is clean under the standing rule. |
