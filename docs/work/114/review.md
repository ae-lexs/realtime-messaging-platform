---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#114
created: 2026-12-06
---
# Work item 114: review against the ticket

**Spec source:** issue #114 (spec of 2026-12-06, decisions D1-D5). **Diff:** PR #128, `main...5b8304d` (base `8ee9e14`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, context packet, diff, PR body, lenses. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes, plus References and Changelog |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: D1-D5 cited to the #114 decision comment (agent-merge queue); #105 D5 (a) cited for porting as its own item. None open |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: item 1 (pre-merge, four files), item 2 (none, stated why), D (CONTRIBUTING L550) |

**Grade:** usable as is.

## Diff stat

`git diff --stat origin/main...5b8304d`: 5 files, +97 / -8.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Hook | `.githooks/pre-commit` (+4 -2) | yes |
| CI | `.github/workflows/gitleaks.yaml` (+4 -3) | yes |
| Make | `Makefile` (+16 -1) | yes |
| Test | `scripts/tests/check-entrypoints.test.sh` (new, 74 lines) | yes |
| Docs | `CONTRIBUTING.md` (1 line) | yes |

Matches the context packet's prediction Pn exactly.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `07e060e` | Reproduced by this review: the `07e060e` test run against the `origin/main` Makefile, hook and workflows gives `7 passed, 7 failed` (the targets, the `.PHONY` entry, the hook's make call, the hook's direct call, the workflow's direct call, `run: make scan`). The test file is the same in `07e060e` and `5b8304d`; the red commit also adds the Makefile `script-test` line | yes (`07e060e` comes before `5b8304d`) |

As the PR body says, the five K2 cases already pass on `main`, because the old hook fails in the fixture for a different reason. This review checked that they do catch the defect with mutants (see Claims).

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| D3: the hook is the factory's file at `b108881` with a `shared-from` header | `.githooks/pre-commit:2` pins `b1088816ddaef4f52276fa8a0894d8867287fceb`. With line 2 removed, the file is byte-identical (`cmp`) to `git show b108881:.githooks/pre-commit` in the factory. `scripts/shared-drift-check.sh .githooks/pre-commit` gives `same ... ok (1 file(s))`, and CI `shared-scripts` passed on `5b8304d` | holds |
| The hook runs `make scan-staged` with the make flags cleared (K2) | `.githooks/pre-commit:14` `exec env -u MAKEFLAGS -u MFLAGS -u GNUMAKEFLAGS make -C "${top}" --no-print-directory scan-staged`. `exec` passes make's exit status through, and `set -euo pipefail` is at :8 | holds |
| D1: `scan` (history) and `scan-staged` (staged) run the script as before; `secrets-scan` stays and runs `scan` | `Makefile:181-191`. `scan` and `scan-staged` are each one recipe line, unchanged from the old `secrets-scan` recipe apart from the mode. `secrets-scan: scan` is a prerequisite-only alias. `ci-local` (`Makefile:121`) still depends on `secrets-scan`, so it reaches `scan` | holds |
| `.PHONY` handling | `Makefile:179` `.PHONY: scan scan-staged`. `secrets-scan` was already on the main list at `Makefile:5`. No file named `scan`, `scan-staged` or `secrets-scan` exists in the repo root | holds (see N2 for the test gap) |
| D2: CI runs `make scan`; job name `gitleaks` and `fetch-depth: 0` unchanged | `.github/workflows/gitleaks.yaml:19-20` (`gitleaks:` / `name: gitleaks`), `:25` `fetch-depth: 0`, `:28` `run: make scan`. The PR head's `gitleaks` run (run 47693578189, head `5b8304d`) logs `Run make scan`, then `scripts/gitleaks-scan.sh history`, `98 commits scanned`, `no leaks found` | holds |
| The job still fails closed: the guards in `gitleaks-scan.sh` survive the move to make | The script is unchanged. make exits non-zero when a recipe line fails. The Makefile has no `.IGNORE`, `.SILENT`, `-` prefix, `MAKEFLAGS` assignment, `include` or parse-time `$(shell)` (grep). The workflow sets no `env:`, so the step's make inherits no `MAKEFLAGS`, and the run log shows the recipe really ran (not `-n`). The Actions default shell is `bash -eo pipefail` | holds (see N3 for the missing guard against future regressions) |
| Required check names unchanged | `gitleaks`, `script-test` and `shared-scripts` all report under the same names on PR #128's checks; 22 of 22 checks pass | holds |
| D4: the factory's entry-point test, pre-commit only, in `make script-test` | Diff against the factory's `scripts/tests/check-entrypoints.test.sh` at `b108881`: only the header comment and the pre-push branch are removed (`:56`, `:59`, `:62-64`). `Makefile:210` adds it to `script-test`. Local run: `14 passed, 0 failed`. `make script-test`: every suite has 0 failures. CI `script-test` passed with `check-entrypoints: 14 passed, 0 failed` | holds |
| The test proves what it claims (mutants) | Mutants copied into a scratch tree with ROOT pointing at the copy. **The hook calls the script directly:** 2 FAIL (`pre-commit calls make scan-staged`, `does not call gitleaks-scan.sh directly`). **The hook runs make without `env -u`:** 2 FAIL on macOS make 3.81 and 4 FAIL on GNU make 4.4.1 (MAKEFLAGS and GNUMAKEFLAGS, `=n` and `=i`). **The hook adds `\|\| true`:** 5 FAIL. **CI step calls the script:** 2 FAIL. **CI step `make scan \|\| true`:** 1 FAIL. **`-` prefix on the `scan` recipe:** 1 FAIL. Survivors: `env -u MAKEFLAGS` only, on make 3.81 (N1); `scan` dropped from `.PHONY` (N2); a job-level `env: MAKEFLAGS: i` in `gitleaks.yaml` (N3); dropping `-u MFLAGS` (harmless: GNU make 4.4.1 ignores `MFLAGS` from the environment, as checked with a failing target and `MFLAGS=n`/`=i`, rc 2 both) | holds for the claims the spec makes; gaps are nice-to-have |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Targets, CI step, re-pinned hook and test, red then green; required checks green | `Makefile:179-191`, `gitleaks.yaml:28`, `.githooks/pre-commit:2,14`, the new test; red `07e060e` reproduced, green `5b8304d`; PR #128 checks 22 of 22 pass | yes |
| D | Documents: CONTRIBUTING L550 | `CONTRIBUTING.md:550` now says CI runs `make scan` (`make secrets-scan` is the same), and the hook runs `make scan-staged` with `MAKEFLAGS`, `MFLAGS` and `GNUMAKEFLAGS` cleared. Both match the code. `CONTRIBUTING.md:465` (`gitleaks` → `.gitleaks.toml`, `scripts/gitleaks-scan.sh`) is still true | yes |

**ADR-014 (L1091):** "A versioned pre-commit hook (`make hooks`) runs the same scan on staged changes, and `make secrets-scan` runs it locally" is still true. The hook still scans the staged changes with the same script and config, and `secrets-scan` survives as an alias of `scan`. The job name, the required status and the pinned container are unchanged. **ADR amendments:** none in the diff, and none needed.

**Public artifacts (PR body):** no local or private filesystem paths, and no wiki-links. Every link is a GitHub URL or a commit SHA. The local-run claims use the `(no link: reason)` escape.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | no | every bullet in What, Why, Trade-offs and Rollout links #114, a D-anchor, factory#77 or a SHA. The two How Tested local-run claims carry `(no link: a local run, recorded in the work item)`. The CI claim links the PR checks page |

**Known failure classes:** K2 (central). The hook clears all three variables (`.githooks/pre-commit:14`), and the test runs `=n` and `=i` through both `MAKEFLAGS` and `GNUMAKEFLAGS` against a failing target (`check-entrypoints.test.sh:62-71`). It binds on CI's GNU make 4.x (N1 covers macOS). The CI step runs make with no inherited flags today (N3). Not a repeat. K1: the guards in `gitleaks-scan.sh` (shallow clone, fewer commits than history, gitleaks error) are unchanged and run under make. K3, K4, K5: no hit. The recipes take no `$` values from callers.

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | The two `GNUMAKEFLAGS` K2 cases prove nothing on macOS's stock GNU make 3.81, which does not read `GNUMAKEFLAGS`. A hook mutated to `env -u MAKEFLAGS make ...` passes 14 of 14 locally on macOS, and fails 2 (the `GNUMAKEFLAGS=n`/`=i` cases) on GNU make 4.4.1. So the PR body's local "14 passed" does not cover that half; CI's `script-test` on ubuntu does (its log shows both cases run). | `scripts/tests/check-entrypoints.test.sh:67`. Host `make --version` gives 3.81. The same mutant in an Alpine container with make 4.4.1 gives `12 passed, 2 failed` | Optional: print `SKIP` (or warn) for the `GNUMAKEFLAGS` cases when `make` is older than 4.0, so a local green says what it proved. The test comes from the factory, so the fix belongs upstream too |
| N2 | nice-to-have | The test asserts only that `scan-staged` is `.PHONY`, not `scan`, the target CI's required check runs. Dropping `scan` from `Makefile:179` passes 14 of 14. Without `.PHONY`, a committed file named `scan` would make `make scan` print "up to date" and exit 0: a green `gitleaks` with no scan. The code is correct today. | `check-entrypoints.test.sh:28`; mutant `.PHONY: scan-staged` gives `14 passed, 0 failed` | Optional: assert `scan` (and `secrets-scan`) are `.PHONY` too; same upstream |
| N3 | nice-to-have | The CI caller now runs make, but nothing guards it against an inherited `MAKEFLAGS`. A job-level `env: MAKEFLAGS: i` added to `gitleaks.yaml` passes the test. Not live: the workflow has no `env:`, and the head's run logs a real scan (98 commits). | `gitleaks.yaml:19-28`; mutant with `env: MAKEFLAGS: i` under `runs-on` gives `14 passed, 0 failed` | Optional: the test refuses `MAKEFLAGS`, `MFLAGS` or `GNUMAKEFLAGS` in `gitleaks.yaml`, or the step runs `env -u MAKEFLAGS -u MFLAGS -u GNUMAKEFLAGS make scan`. The factory's workflow is the same, so decide it there first |
| N4 | nice-to-have | `scripts/hook-check.sh` (shared) watches `.githooks` and `scripts/gitleaks-scan.sh` and says "the hook execs it" (`:19`, `:31`). Since this PR, the hook also depends on the `scan-staged` recipe in `Makefile`, so a change to that recipe on `main` does not raise the stale-hook warning. The PR does not make this worse in practice: the hook runs the branch's own Makefile, and CI's `gitleaks` is the backstop. | `scripts/hook-check.sh:19,31` (same as the factory's at `b108881`) | Follow-up in the factory (shared script); a local edit would drift |

## Raise the bar (not blocking)

- `Makefile:179` adds a second `.PHONY` line, while every other target is on the main list at `Makefile:5-8`. Adding `scan scan-staged` there would follow the file's convention. The test regex accepts either.
- `.IGNORE: scan` (or `.IGNORE:` with no targets) would also turn a failed scan into exit 0, and the test would not notice. A cheap extra assertion: the Makefile has no `.IGNORE`.
- The PR body's trade-off "macOS and Linux developer machines have it" could cite the GNU make version as well: K2 coverage of `GNUMAKEFLAGS` depends on it (N1).

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: to be checked after the review commit (all 22 checks pass on `5b8304d`)

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #128 against #114. |

**Verdict: PASS**
