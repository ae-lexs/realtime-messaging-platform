---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#105
created: 2026-12-06
---

# Work item 105: review against the ticket

**Spec source:** issue #105 and `docs/work/105/spec.md` (spec template v0.1). **Diff:** PR #115, `main...c2a0381` (red 72a6788, green c2a0381; base 801128a).
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, issue body, PR body, diff, review template, review lenses, known failure classes, plus a read-only checkout at c2a0381. DoD item 4 (lint rule) is split out to #116 by recorded decision and is not judged here. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, all present, plus rollback criteria and changelog. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. D1-D5 decided by the orchestrator under Alexis's delegation (issuecomment-7448504800, 7450550076); the split cited (issuecomment-7450805599). D6 appears only in the issue body, not the spec's table (it moved to #116 with the split, so no gap for this PR). |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Item 4 struck through and pointed at RMP#116. |

Minor gap: measurement 2's literal query (`git grep -l 'lib/tmp.sh" || exit 2' -- scripts | grep -v tmp.test.sh | wc -l`) returns **19** at c2a0381, not 18, because it also matches the usage comment on line 6 of `scripts/lib/tmp.sh`. The suite's own anchored regex counts 18, which is correct. See N2.

**Grade:** usable with the gap above.

## Diff stat

`git diff --stat 801128a c2a0381`: 23 files changed, 372 insertions, 42 deletions.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Helper (new, shared copy) | `scripts/lib/tmp.sh` | yes (solution 1) |
| Re-pinned shared copies | `adr-amendment-check.sh`, `gitleaks-scan.sh`, `shared-drift-check.sh`, `tests/gitleaks-scan.test.sh`, `tests/hook-check.test.sh` | yes (solution 2) |
| Local scripts moved to the helper | `assignee-check.sh`, `branch-name-check.sh`, `pr-body-check.sh`, `pr-title-check.sh`, `auth-keys.sh`, `govulncheck.sh`, `arch-check.sh` | yes, except `arch-check.sh`: it landed in #111 after the spec and carried its own fail-closed temp code. Moving it is required by DoD 2 ("every local temp path"); the PR body names it. Not a finding. |
| Local suites moved to the helper | `tests/assignee-check.test.sh`, `tests/branch-name-check.test.sh`, `tests/pr-body-check.test.sh`, `tests/pr-title-check.test.sh`, `tests/govulncheck.test.sh`, `tests/inspect.test.sh` (6) | yes (solution 3) |
| New test | `scripts/tests/tmp.test.sh` | yes (solution 4) |
| CI, Makefile, docs | `.github/workflows/shared-scripts.yaml`, `Makefile`, `CONTRIBUTING.md` | yes (solutions 6, 7; DoD 3) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `72a6788` | Re-run by the reviewer from `git archive 72a6788 scripts` in a scratch folder under `/bin/bash` 3.2.57: `tmp: 44 passed, 19 failed (18 targets)`; each of the 18 callers fails "does not source lib/tmp.sh (not run)", plus "ran 18 targets; the files that source the helper are 0". Matches the PR body. | yes (72a6788 is the parent of c2a0381) |

Note: the red is structural (does the caller source the helper), not behavioural; the behavioural defect proof (assignee-check.sh on 801128a deletes the sentinel under bash 3.2) is a local run, recorded in the work item, not linked. The reason (running old code can remove a real folder) is stated in the PR body and the suite header. Acceptable; see Raise the bar.

## Claims checked against the diff

| Ticket / PR claim | Where it holds | Result |
|---|---|---|
| Helper is a shared copy pinned to factory `b93c3df` | `scripts/lib/tmp.sh:1`; `shared-drift-check.sh` reports `same scripts/lib/tmp.sh (…@b93c3df …)` | holds |
| Five shared copies re-pinned to `b93c3df`, no RMP edits | headers in the five files; drift check `same` on all five, `ok (9 file(s))`, exit 0 (reviewer run at c2a0381) | holds |
| `.githooks/pre-commit`, `hook-check.sh`, `adr_amendment_check.py` stay at `3aa2d0b` (D5) | drift check output | holds |
| 13 local scripts and suites now use `tmp_dir`/`tmp_file` | 7 scripts + 6 suites (counted from `git grep -nE 'tmp_(dir|file)' -- scripts`) | holds |
| 18 files source the helper; suite runs 18 targets | anchored regex in `tmp.test.sh`; `tmp: 63 passed, 0 failed (18 targets)` under `/bin/bash` 3.2; `60 passed, 0 failed (18 targets)` under bash 5.3 in Docker (3 macOS-only `/private/tmp` cases skipped) | holds |
| Temp-command lines under `scripts/` outside the helper: 24 → 0 | `git grep -n mktemp -- . ':!scripts/lib/tmp.sh'` at c2a0381: only `Makefile:137,143,152`, `CONTRIBUTING.md:600` and old `docs/work/*/review.md` prose | holds |
| `make script-test` existing suites pass with the counts in the PR body | reviewer ran all nine at c2a0381: gitleaks-scan 7, hook-check 7, inspect 20, dashboard-check 13, pr-body-check 31, pr-title-check 23, branch-name-check 25, assignee-check 16, govulncheck 34, all 0 failed | holds |
| `tmp.test.sh` refuses (exit 2) when it can't list tracked files (K1) | `tmp.test.sh:181-182`; observed incidentally: run on a checkout whose `.git` gitfile is unreachable printed `tmp.test: cannot list the tracked files under scripts/` and stopped | holds |
| `tmp.test.sh` in `make script-test` and in the `shared-scripts` job | `Makefile` script-test recipe; `.github/workflows/shared-scripts.yaml` new step (job runs on every PR to and push to `main`, no path filter) | holds |
| No lint rule claimed in this PR | PR body Trade-offs says the check is out of scope, tracked in #116; CONTRIBUTING states the rule but claims no check enforces it beyond `tmp.test.sh`; issue body lists it as out of scope | holds |
| Helper header names `scripts/mktemp-check.sh`, which doesn't exist yet | disclosed in PR body Trade-offs; copy can't be edited | holds (disclosed) |
| `auth-keys.sh`: an empty file can be left if the second `tmp_file` fails | `scripts/auth-keys.sh:56-68`; disclosed in PR body | holds (disclosed) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Helper per D1; five shared copies re-pinned; drift check green | `scripts/lib/tmp.sh` at `b93c3df`; drift check exit 0, 9 copies, all `same` | yes |
| 2 | Every local temp path through the helper; no tracked shell file names the command outside it, except the Makefile uses | `git grep` above; the two test files spell it `mk""temp` (as the factory test does) | yes |
| 3 | `tmp.test.sh` red on the nine first, green on the head, in `make script-test` and the `shared-scripts` job | red 72a6788 (19 failed, all 18 callers named, a superset of the nine); green c2a0381 under bash 3.2 and 5.3; Makefile and workflow lines | yes |
| 5 | `Makefile` per D4 (listed exceptions) | Makefile's three `f="$$(mktemp)"; trap 'rm -f "$$f"' EXIT` uses unchanged; listed under **Exceptions** in CONTRIBUTING Temp paths | yes |
| D | Documents: CONTRIBUTING Temp paths rule and Shared scripts note; factory item for `tmp.sh` wording (D1 a) | `CONTRIBUTING.md` §Shared scripts, §Temp paths, CI list item 18; matches the code except two small wording gaps (N1, N4). Factory item: factory#108, done, linked from the issue | yes |

## Shell correctness of the callers

- Every `tmp_dir`/`tmp_file` call is a plain command on its own line, never in `$( )`, backticks or a pipeline (all 21 sites from `git grep`).
- Every sourcing line is `. "${BASH_SOURCE%/*}/[../]lib/tmp.sh" || exit 2`, after `set -euo pipefail` / `set -uo pipefail`.
- The cleanup trap is set after the call in every file; on the next line in all but `auth-keys.sh` (see N1).
- The helper fails with `exit 2` in the caller's own shell (not a subshell), so `set -e` or its absence doesn't matter; the suites use `set -uo pipefail` without `-e` and are still covered.
- bash 3.2: nothing new beyond what the factory helper uses (`printf -v`, `${!var}`, the double-bracket `=~` test, `local`); suite green on `/bin/bash` 3.2.57.
- K1: listing failure refuses. K2/K5: Makefile change only adds a recipe line, no `$` data passed to make. K3: each call stops the script before the trap. K4: n/a. No repeat of a known class.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | no | every checkable claim carries a link or a `(no link: reason)`; "required `shared-scripts` job" rests on the spec's context table rather than its own link (Raise the bar) |

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | `auth-keys.sh` doesn't follow CONTRIBUTING's "set the cleanup trap on the next line": two `tmp_file` calls, then `cleanup()`, then `trap cleanup EXIT` about ten lines later. If the second call fails, the first leaves an empty 0600 file in the temp root (no key material). Disclosed in the PR body; shape kept per spec step 3. | `scripts/auth-keys.sh:56-68`; `CONTRIBUTING.md` §Temp paths bullet 2 | Optional: one `tmp_dir` with both files inside it and the trap on the next line, or note `auth-keys.sh` as the one exception in CONTRIBUTING. |
| N2 | nice-to-have | Spec measurement 2's query counts 19, not 18: it matches the usage comment in `scripts/lib/tmp.sh:6`. The suite's anchored regex is right; the spec's query is not. | reviewer run of the spec query at c2a0381 → 19 | Fix the query in the spec (exclude `scripts/lib/tmp.sh` or anchor at `^\. `). |
| N3 | nice-to-have | `tmp.test.sh` header cites the factory standard at `blob/main` (moves), while CONTRIBUTING pins `b93c3df`. | `scripts/tests/tmp.test.sh:5` | Pin to the same commit. |
| N4 | nice-to-have | CONTRIBUTING documents `tmp_dir VAR` without the optional `[PARENT]` and its "must be under the temp root" limit; `tmp.test.sh:124` itself uses `tmp_dir X /tmp`. | `CONTRIBUTING.md` §Temp paths bullet 2; `scripts/lib/tmp.sh:7-8` | Write `tmp_dir VAR [PARENT]` with the limit. |

## Raise the bar (not blocking)

- A behavioural red as well as a structural one: run each old caller from a sentinel inside a throwaway copy of the repo (so a caller that `cd`s to its root removes only the copy), and commit the log, so the defect proof is linkable instead of "a local run".
- Detection depends on one exact sourcing-line spelling on both sides of the count; a caller that sources the helper another way (`source`, a different path form) is invisible to `tmp.test.sh`. #116's lint rule should also enforce that spelling.
- Link the claim that `shared-scripts` is a required check (branch-protection read-back or the decision comment), as #87 did for Architecture.
- Commit the `make script-test` and drift-check outputs to the work item so the PR body can link them.

## Gate

- [x] `review.md` committed on the PR head (orchestrator, after this review)
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (two wording gaps, N1 and N4, nice-to-have)
- [ ] Head still green after this commit: read by the orchestrator after the push (manifest log). CI check run not seen by this reviewer (local: tmp.test.sh green on bash 3.2 and 5.3, drift check exit 0, nine suites green)

**Verdict: PASS.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #115 against #105. |
