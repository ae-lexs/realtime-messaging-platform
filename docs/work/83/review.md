---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#83
created: 2026-12-05
---

# Work item 83: review against the ticket

**Spec source:** issue #83 (spec template v0.1). **Diff:** PR #99, `main...b884575`.
**Reviewer:** a fresh-context subagent, 2026-12-05. It was given the spec, the diff, the PR body and the review lenses, and could read and run the branch's worktree. It saw no manifest, issue or session notes. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: D1–D3 and the appetite answered ([decisions](https://github.com/ae-lexs/realtime-messaging-platform/issues/83#issuecomment-7432936140)) |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes |

**Grade:** usable with the gaps below. N6 has three wording defects: (1) step 5 put the head ref on make's command line, which make expands, and the code rightly uses `env`; (2) the test plan said an empty name exits 1, but a usage error exits 2; (3) "make … exits 1" can't hold, because make exits 2 when a recipe fails. All three are fixed in the spec.

## Diff stat

| Area | Files | Inside the predicted set? |
|---|---|---|
| Check | `scripts/branch_name_check.py`, `scripts/branch-name-check.sh` | yes |
| Test | `scripts/tests/branch-name-check.test.sh`, `scripts/tests/fixtures/branch-name/past-branches-1-93.txt` | yes |
| Build | `Makefile` | yes |
| CI | `.github/workflows/branch-name.yaml` | yes |
| Docs | `CONTRIBUTING.md` | yes |

7 files, +323 −2. Nothing changed in `internal/`, `cmd/`, `terraform/` or `proto/` (context P5).

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| [`a474e6a`](https://github.com/ae-lexs/realtime-messaging-platform/commit/a474e6a) | `scripts/tests/branch-name-check.test.sh` at that commit: 0 passed, 24 failed, the check not yet present (no link: a local run) | yes (`cd708a2` follows: 24 passed) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| 1. A uv Python check that reads the types from CONTRIBUTING.md; the full shape; a 40-character slug; exits 0, 1 or 2 | `scripts/branch_name_check.py` (`FORM`, `SLUG_MAX`, `table`) | holds. The type is matched as `[a-z]+`, then checked against the table, not built into the pattern as an alternation; same result for today's types (N5) |
| 2. A wrapper that runs it in the pinned uv container | `scripts/branch-name-check.sh` | holds; a container exit above 2 is mapped to 2 |
| 3. `make branch-name-check`: the current branch, or `BRANCH=` | `Makefile` `branch-name-check` | holds (ran on the current branch: rc 0) |
| 4. Fixture test, added to `make script-test` | `scripts/tests/branch-name-check.test.sh`; `Makefile` `script-test` | holds: 25 passed on macOS |
| 5. CI job on `pull_request` with the head ref passed through `env` | `.github/workflows/branch-name.yaml` | holds. `contents: read`, `persist-credentials: false`, no `${{ }}` in `run:` |
| 6. CONTRIBUTING.md: a Branch Names section, D1, D2, item 13 in Pull Request Checks | `CONTRIBUTING.md` | holds |
| 7. Required checks updated after the merge | n/a | out of scope (verify) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Check, wrapper, test and make target | the four files in the diff | yes |
| 2 | CI job green on the PR head | [branch-name-check run 47486500963](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47486500963/job/145569278716); 17/17 on b884575 | yes |
| 3 | Measurement 3 recorded on #83 | [issuecomment-7433013188](https://github.com/ae-lexs/realtime-messaging-platform/issues/83#issuecomment-7433013188) | yes |
| D | Documents: `CONTRIBUTING.md` | The shape, the 40-character limit, the commands, D1 and D2 match `FORM`, `SLUG_MAX` and the make target. Both documented commands ran correctly | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go in the diff |
| L2 A PR claim without a link to its source | yes, 2 (fixed) | How Tested, "Injection" (the command-line half); Trade-offs, "Not yet required" |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important (L2) | The PR body claims the command-line make form "created the file", with no link or `(no link: …)` | PR body, How Tested | fixed: `(no link: a local run on b884575, also reproduced on GNU make 4.3 by the review)` |
| F2 | important (L2) | "Approved for after the merge" is a decision claim with no link | PR body, Trade-offs | fixed: links the [decisions](https://github.com/ae-lexs/realtime-messaging-platform/issues/83#issuecomment-7432936140) |
| N1 | nice-to-have | Through make, a failing name exits 2, the same as a usage error. CI is unaffected | `make branch-name-check BRANCH=work/84` → rc 2 | open; spec wording fixed (N6). Call the script directly when 0/1/2 matter |
| N2 | nice-to-have | Python's `$` matches before a trailing newline, so `'feat/1-a\n'` passes. Git refnames can't contain one | `scripts/branch_name_check.py` `FORM.match` | open; fix with `fullmatch` |
| N3 | nice-to-have | Leading zero, double hyphen, uppercase, underscore and a second slash all print one generic message, and the tests assert only that string | test cases "issue with a leading zero" … "a second slash" | open |
| N4 | nice-to-have | The `help` text for `script-test` doesn't mention the branch-name test | `Makefile` `help` | open |
| N5 | nice-to-have | `[a-z]+` for the type rules out a future type with a digit or hyphen; building the alternation from the table keeps one source | `FORM` | open |
| N6 | nice-to-have | Spec wording: step 5's command-line form, the empty name's exit code, make's exit code | spec | fixed in the spec |

No critical findings. The two important findings (lens L2) are fixed in the PR body, and no code changed.

Verified safe: make leaves a `BRANCH` value from the environment as literal text and expands the same value on its command line (GNU make 3.81 on macOS, 4.3 on Debian); the injection test can fail. No test passes vacuously: each case checks both the exit code and the output, the past-refs loop needs n > 0, and the injection case needs the literal text. The test is portable between BSD and GNU (`sed` BRE, `mktemp -d`, `<<<`).

## Raise the bar (not blocking)

- Return a distinct reason for each failure and assert each one in the tests (N3).
- Add a trailing-newline case once `fullmatch` is used (N2).
- Add `edited` to the workflow's `types` only if retargeting the base matters (it doesn't today; branches are based off `main`).

## Gate

- [x] `review.md` committed on the PR head
- [x] No open critical or important findings (F1 and F2 are fixed in the PR body)
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: see the manifest log

## Changelog

| Date | Change |
|---|---|
| 2026-12-05 | Review attempt 1 of PR #99 against #83. |
