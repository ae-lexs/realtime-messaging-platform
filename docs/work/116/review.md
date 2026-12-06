---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#116
created: 2026-12-06
---

# Work item #116: review against the ticket

**Spec source:** `docs/work/116/spec.md` (spec template v0.1) and issue https://github.com/ae-lexs/realtime-messaging-platform/issues/116 with its decision comment https://github.com/ae-lexs/realtime-messaging-platform/issues/116#issuecomment-7452695081. **Diff:** PR https://github.com/ae-lexs/realtime-messaging-platform/pull/119, `a786781...ccd3e6e`.
**Reviewer:** fresh-context Claude reviewer, 2026-12-06. Context given: spec, context packet (`docs/work/116/context.md`), issue and comments, PR body, CI checks, diff, the factory source at `668d37f` (`scripts/mktemp-check.sh`, `scripts/tests/mktemp-check.test.sh`, `.githooks/pre-commit`), the factory's shared-scripts standard, known failure classes, review template, review lenses and public-artifact standard. Read-only detached checkout at `ccd3e6e`. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes. #105 D2 (a), D4 (a), D6 (a) cited (https://github.com/ae-lexs/realtime-messaging-platform/issues/105#issuecomment-7450550076); appetite and the comment-move fix are agent decisions under the overnight experiment, recorded at https://github.com/ae-lexs/realtime-messaging-platform/issues/116#issuecomment-7452695081. Nothing left for approval |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes (items 1, 2, D; all pre-merge) |

**Gaps (spec and context, not the diff):**
- Context §2 says every shared copy was pinned at `b93c3df`. At `a786781` three were pinned at `3aa2d0b`: `.githooks/pre-commit`, `scripts/hook-check.sh`, `scripts/adr_amendment_check.py` (see the removed header lines in the diff). E2 (`git diff b93c3df 668d37f -- scripts/`) therefore did not cover them, and spec step 1 ("re-pin every shared copy ... no content change") could not hold for `.githooks/pre-commit`, whose source changed between `3aa2d0b` and `668d37f` (factory#77). The executor caught this and kept that pin (below).
- The context packet still has template placeholders: "Read against: `main` @ `<sha>`" and the "<One or two lines: the scope ...>" line.
- P1 named "CI's `shared-scripts` job" as a way to see the red; no CI ran on the red commit (0 check runs on `df4fa62`). The red is a local run, disclosed in the PR body and reproduced here.

**Grade:** usable with the gaps above.

## Diff stat

`git diff --stat a786781...ccd3e6e`: 17 files, +183 / -16.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Shared copies' headers (re-pin to `668d37f`) | `scripts/{adr-amendment-check,gitleaks-scan,hook-check,shared-drift-check}.sh`, `scripts/adr_amendment_check.py`, `scripts/lib/tmp.sh`, `scripts/tests/{gitleaks-scan,hook-check}.test.sh` (1 line each) | yes |
| New shared copy | `scripts/mktemp-check.sh` (+60) | yes |
| New suite | `scripts/tests/mktemp-check.test.sh` (+90) | yes |
| Four comment moves | `scripts/{assignee,branch-name,pr-body,pr-title}-check.sh` (+2/-1 each) | yes |
| Make and CI | `Makefile`, `.github/workflows/shared-scripts.yaml` | yes |
| Docs | `CONTRIBUTING.md` (+1) | yes |

Nothing under `internal/`, `cmd/` or `terraform/` (context Pn holds).

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `df4fa62` | Reproduced from `git archive df4fa62` in a fresh repo: `scripts/tests/mktemp-check.test.sh` prints `mktemp-check: 24 passed, 1 failed`, exit 1; the one failure is "this repo", naming `scripts/assignee-check.sh:29`, `scripts/branch-name-check.sh:35`, `scripts/pr-body-check.sh:36`, `scripts/pr-title-check.sh:35` ("a helper call must be one plain call alone on its line"). `scripts/mktemp-check.sh` alone exits 1 with the same four lines; `make mktemp-check` exits 2. This is the stated reason (E3, the trailing comment holding `;`). No committed red log: a local run, disclosed in the PR body | yes. `df4fa62` adds the rule, suite, make target and CI steps; `ccd3e6e` (green) changes only the four comment lines and `CONTRIBUTING.md` |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| 1a. Re-pin every shared copy's header to `668d37f`, no content change | 9 copies re-pinned, header line only. `scripts/shared-drift-check.sh` at `ccd3e6e`: `same` for all 10 files, `shared-drift-check: ok (10 file(s))`, exit 0. Factory `git diff --stat b93c3df 668d37f -- scripts/ .githooks/` shows only `scripts/mktemp-check.sh`; `git diff --stat 3aa2d0b 668d37f` over the three `3aa2d0b` copies shows only `.githooks/pre-commit` | holds, with one justified exception: `.githooks/pre-commit` |
| 1a exception. `.githooks/pre-commit` keeps `3aa2d0b` | The factory's file at `3aa2d0b` equals RMP's copy minus the header; at `668d37f` it differs (it runs `make scan-staged` with `MAKEFLAGS` cleared, factory#77). Re-pinning would fail the drift check or require porting factory#77, which is https://github.com/ae-lexs/realtime-messaging-platform/issues/114 (open). Disclosed in the PR body What and Trade-offs | correct |
| 1b. `scripts/mktemp-check.sh` added as a shared copy at `668d37f` | `git show 668d37f:scripts/mktemp-check.sh` diffed against the copy: the only difference is the added header line 2 | holds |
| 2. `make mktemp-check`; a step in `shared-scripts`; joins `ci-local` and `ci-fast` | `Makefile` target `mktemp-check` (recipe `scripts/mktemp-check.sh`), `.PHONY`, `help`, `ci-local` and `ci-fast` prerequisites. `.github/workflows/shared-scripts.yaml`: two new steps, the suite then `make mktemp-check`. The workflow runs on every PR to and push to `main`. Run https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47616344204: steps ran, `mktemp-check: 25 passed, 0 failed` and `mktemp-check: clean`. A violation fails the step: the red copy gives `make mktemp-check` exit 2 under the step's `bash -e` | holds |
| 3. `scripts/tests/mktemp-check.test.sh`: fixtures at test time, must-fail refused (exit 1), must-pass clean, usage and non-repo exit 2, this repo clean; in `make script-test` and `shared-scripts` | Suite body equals the factory's at `668d37f`; only the header comment differs (RMP's own file, issue references made absolute). 20 must-fail cases, the `#!/bin/sh` case, one must-pass repo, `--bogus` exit 2, non-repo root exit 2, this repo. Local `/bin/bash scripts/tests/mktemp-check.test.sh`: 25 passed, 0 failed. Listed in `script-test`; CI step present | holds |
| 4. Each of the four `tmp_dir work` trailing comments moves to the line above | `ccd3e6e`, the four scripts: comment on its own line, `tmp_dir work` alone, trap on the next line unchanged. `scripts/mktemp-check.sh`: `mktemp-check: clean` | holds |
| 5. CONTRIBUTING.md, Temp paths names the rule and where it runs | `CONTRIBUTING.md` Temp paths, new bullet: what fails, the trailing-comment case, `make mktemp-check` in `ci-local` and `ci-fast`, the `shared-scripts` step after the suite, heuristic vs `tmp.test.sh`, the `Makefile` outside its scope. Each statement checked against `scripts/mktemp-check.sh` and the Makefile and workflow; all true | holds |
| Measurement: findings 4 to 0 | Baseline 4 (red reproduction above); head 0 (CI log of run 47616344204; local run) | holds |
| No regression in the existing temp guarantee | `/bin/bash scripts/tests/tmp.test.sh`: `tmp: 64 passed, 0 failed (19 targets)` locally (61 in CI, same 19 targets); the new suite is discovered by the loop over `scripts/tests/*.test.sh` and counted. `scripts/claims-check.sh`: 24 claims, 0 failing | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Shared copies at `668d37f`, `scripts/mktemp-check.sh` added, drift check passes | Claims 1a, 1b; drift check ok over 10 files locally and in run 47616344204. `.githooks/pre-commit` stays at `3aa2d0b` by necessity (claim 1a exception) | yes |
| 2 | `make mktemp-check`, step in `shared-scripts`, test suite failing on a fixture | Claims 2, 3; red reproduction shows the suite and target fail on a violation | yes |
| D | Documents: `CONTRIBUTING.md` Temp paths | Bullet added and accurate (claim 5). Two related lines elsewhere in `CONTRIBUTING.md` are not updated; neither is in the definition of done (N2, N3) | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go in the diff |
| L2 A PR claim without a link to its source | no | Every checkable claim links a commit, file at `ccd3e6e`, issue or decision comment; the two local runs use `(no link: ...)` with a reason. `scripts/pr-body-check.sh` on the body: PASS, 2 escapes |

## Known failure classes

| Class | Hit? | Where |
|---|---|---|
| K1 Fail closed on missing, unreadable or unexpected input | in the copied source only (N1) | `scripts/mktemp-check.sh`: a tracked shell file it cannot read is skipped (`head ... \|\| continue`), and the run reports `clean`; a repo with no shell files also reports `clean`. Reproduced on a scratch fixture: unreadable file with a direct temp call, exit 0 `clean`; readable, exit 1. The non-repo root and usage cases do fail closed (exit 2, tested) |
| K2 `make` inherits `MAKEFLAGS` | no | No script in the diff calls make. The CI step calls `make mktemp-check` from a clean job environment |
| K3 A failed step stops what follows | no | Make recipes stop on failure; in the suite, a failed fixture setup makes `check` exit 2, which fails its case rather than passing it |
| K4 Check after the thing exists | no | n/a |
| K5 `$()` in values passed to make | no | The new recipe takes no values |

## Public artifacts

`scripts/public-artifact-check.sh` (factory) with the operator's deny file, on the PR body and the issue's comments: `clean (2 input(s), 17 patterns)`. No local paths, vault references or wiki-links.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | **K1 in the shared source: an unreadable tracked shell file, or no shell files at all, gives `mktemp-check: clean`.** Not important for this PR: the copy must stay byte-identical to `668d37f` (#105 D2 (a)), so the fix belongs in the factory first (D6 pattern); the rule is a heuristic and `tmp.test.sh` is the guarantee; a CI checkout's files are readable | `scripts/mktemp-check.sh` loop (`head -n 1 ... \| grep -qE ... \|\| continue`; no zero-files check); scratch fixture: `chmod 000` on a file holding a direct temp call, exit 0 | File a factory issue; re-pin here when it lands |
| N2 | nice-to-have | **A second make target whose rule runs on the host.** `CONTRIBUTING.md` Docker-Only Toolchain says "Every Makefile target delegates to a Docker container". `mktemp-check` runs host bash, git and awk. ADR-014's listed ban (`go`, `buf`, `golangci-lint`, `terraform` on the host) is not broken, there is precedent (`check-no-aws`, `hook-check` already run on the host), and the target's help line says "host bash, git and awk" as `script-test`'s does. But the sentence in CONTRIBUTING was already false and is now false once more | `Makefile` `mktemp-check`, `check-no-aws`, `hook-check`; `CONTRIBUTING.md` Docker-Only Toolchain; `docs/adr/ADR-014.md` critical design principle | Follow-up: list the host-run targets (and their tools: bash, git, awk) as an exception in CONTRIBUTING, or wrap them in a container |
| N3 | nice-to-have | **The Shared scripts section links the standard at `b93c3df`,** whose table does not list `scripts/mktemp-check.sh`; the copies now pin `668d37f` | `CONTRIBUTING.md` Shared scripts, "Standard:" link | Re-pin the link to `668d37f` |
| N4 | nice-to-have | **No fixture for the case that caused the red:** a plain helper call with a trailing comment holding `;` (or `&`, `\|`, a backtick). The new CONTRIBUTING bullet documents exactly that; today only the self-check on this repo caught it, and that disappears once the four comments move | `scripts/tests/mktemp-check.test.sh` must-fail list (`helper-semicolon` uses a `;` in code, not in a comment) | Add one must-fail case, e.g. `tmp_dir T   # a; b`, in the factory suite and here |

No critical or important findings.

## Raise the bar (not blocking)

- `scripts/tests/mktemp-check.test.sh` is the factory's suite with a new header only. Adding it to the factory's shared-scripts table (as `gitleaks-scan.test.sh` and `hook-check.test.sh` are) would let the drift check keep it in step with the rule it tests; today a factory change to the suite would not reach RMP.
- The suite's header comment line 4 runs to about 140 characters ("adapted from the factory's suite at 668d37f, RMP's own file, not a shared copy): the temp command's name ..."); rewrapping would make it read as a sentence.
- Context packets should be checked for leftover placeholders before the spec stage starts from them.

## Gate

- [ ] `review.md` committed on the PR head (this reviewer is read-only; the orchestrator commits it)
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (`CONTRIBUTING.md` Temp paths)
- [ ] Head still green after this commit: to be checked once `review.md` is committed. At `ccd3e6e`, all 21 checks pass, including `shared-scripts` (https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47616344204/job/145977224767)

**Verdict: PASS.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR https://github.com/ae-lexs/realtime-messaging-platform/pull/119 against #116. |
