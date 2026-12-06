---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#112
created: 2026-12-06
---

# Work item #112: review against the ticket

**Spec source:** issue [#112](https://github.com/ae-lexs/realtime-messaging-platform/issues/112) and its decision comment ([issuecomment-7453681798](https://github.com/ae-lexs/realtime-messaging-platform/issues/112#issuecomment-7453681798)), spec `docs/work/112/spec.md`, context packet `docs/work/112/context.md`. **Diff:** PR [#123](https://github.com/ae-lexs/realtime-messaging-platform/pull/123), `8633ff3...4781bf1`.
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, context packet, issue and comments, diff, PR body, CI, and attempt 1's review (`docs/work/112/review.md`, in the diff). **Attempt:** 2

Attempt 2 adds red [b7a9c9f](https://github.com/ae-lexs/realtime-messaging-platform/commit/b7a9c9fbfcea96412c73025ad7415449e43b11ba) (grep, awk and sed shim cases) and green [4781bf1](https://github.com/ae-lexs/realtime-messaging-platform/commit/4781bf14d64914e015c87dd6da8546231f3aa82d) on top of attempt 1's head `073f642`. This review checks that attempt 1's F1 is fixed, and reviews the whole PR again.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, all seven, plus rollback criteria. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. Scope cites the issue. The method, the offline suite and the appetite are agent decisions cited to [issuecomment-7453681798](https://github.com/ae-lexs/realtime-messaging-platform/issues/112#issuecomment-7453681798). None is left open. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. The gap attempt 1 found is still there: the Documents row and the context packet's file prediction (Pn) leave out `docs/standards/GO.md`. Its sentence at `8633ff3` ("The count does not catch a misspelt package pattern") had to change, and the diff changes it correctly (N5). |

**Grade:** usable with the gap above.

## Diff stat

`git diff --stat 8633ff3...4781bf1`: 11 files, +532 / -6.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Check | `scripts/arch-check.sh` (+59/-6 net) | yes |
| Suite | `scripts/tests/arch-check.test.sh` (+81), `scripts/tests/fixtures/arch-check/` (`clean`, `coloured`, `failing`, `missing-rule-line`, `no-package` `.log`) | yes |
| Make | `Makefile` (+1: `script-test` runs the suite) | yes |
| Docs | `CONTRIBUTING.md` (+1/-1) | yes |
| Docs | `docs/standards/GO.md` (+1/-1) | no, but required; N5 |
| Review | `docs/work/112/review.md` (attempt 1) | yes (the review stage writes it) |
| Proof | `arch-go.yml` changed in `f680b3a`, restored in `88c7b22`; net zero (`git diff 8633ff3 4781bf1 -- arch-go.yml` is empty) | yes |

Nothing in `internal/` or `cmd/`. The merge base is `8633ff3`, the spec's base.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `388b6bd` | Attempt 1 reran it: suite 6 passed, 2 failed against `main`'s script (the misspelt-pattern and missing-rule-line reports both exit 0). | yes, before green `7495df5` |
| `b7a9c9f` | Rerun by this reviewer on `b7a9c9f`'s tree: `arch-check: 8 passed, 3 failed`. The grep shim case gets exit 0 (`Compliance: 100% (PASS)` with the misspelt pattern), and the awk and sed shim cases exit 2 through errexit with no `arch-check:` message. This matches the commit message and the PR body. | yes, before green `4781bf1` |

At head `4781bf1` the suite is `11 passed, 0 failed` locally, and in CI's [`script-test` job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47660436721) on `4781bf1` (log: `arch-check: 11 passed, 0 failed`).

## Is attempt 1's F1 fixed?

Attempt 1's F1: the empty-rule decision was `if grep -qv '^RULES ' ...`. errexit is off inside an `if`, so a grep error read as "no empty rule" and the script exited 0.

At `4781bf1` (`scripts/arch-check.sh` lines 103-145) the script no longer calls grep. awk decides: it prints `PAT <pattern>` per empty rule, then `RULES <n>` and `EMPTY <n>` in `END`. The `sed | awk` pipeline runs under `pipefail` with an explicit `|| { ...; exit 2; }`. Bash then reads awk's lines with a `case` (no external tool), refuses unless `EMPTY` matches `^[0-9]+$`, refuses unless `RULES` equals `Total Rules` as a string, and refuses when `EMPTY` is not 0. The `Total Rules` read (`sed | head`, line 87) got the same `|| exit 2` guard (attempt 1's N1).

The reviewer tried to break it with a stub `docker` like the suite's, and shims first on `PATH`:

| Probe | Result |
|---|---|
| `grep`, `awk`, `sed`, `head` each a shim exiting 2, misspelt-pattern report | exit 2, `could not read arch-go's report (exit 2)` each time |
| The same four with `arch-check.sh` itself run by macOS bash 3.2.57 (a `bash` symlink to `/bin/bash` first on `PATH`, so the shebang's `env bash` finds it) | exit 2 each time; the five fixtures give 0, 2, 2, 1, 0 as under bash 5 |
| A copy with `set -e` removed (the K3 test), failing awk, failing sed, clean, misspelt | 2, 2, 0, 2 |
| awk shim exiting 0 but printing malformed output: nothing; `RULES 8` only; `EMPTY 0` only; `EMPTY x`; `EMPTY ` (empty); `EMPTY 0 ` (trailing space); `EMPTY -1`; `RULES  8` (two spaces); `RULES 9` | exit 2 every time: "could not count the rules matching no package" or "N rule line(s) ... but Total Rules is 8" |
| Report shapes with the real awk: first rule empty; first and last empty (both named); a rule with pattern `''`; Package lines indented with spaces instead of a tab (all 8 named); CRLF line ends (clean passes, misspelt refused); a failing rule whose only detail is a depends line (refused, exit 2); one rule line too many (`9 rule line(s)`); a pattern spelled `EMPTY 0` with no packages (named, exit 2: the `PAT ` prefix keeps it out of the count) | each as expected |
| `rc` file holding `x` or empty | exit 2, `arch-go exited x` / `arch-go exited ` |
| The awk program alone under gawk, mawk (Debian bookworm), busybox awk (Alpine 3.22) and macOS awk, on all 14 shapes above | identical `PAT`/`RULES`/`EMPTY` output in all four |

The only way left to pass a rule matching no package is an awk that runs cleanly and prints a false `EMPTY 0`, which no check can defend against. **F1 is fixed.** N1 is fixed too.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| Refuse (exit 2, own message) a rule whose `package` matches nothing | `scripts/arch-check.sh` lines 103-145; suite case "a rule matching no package is refused, pattern named". CI at `f680b3a` ([run 47623115573](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623115573), conclusion failure) refused the planted `**.internal.evnets.**`. | holds |
| Find a rule's packages from arch-go's own report, not `go list` plus a copy of its matcher | The awk counts `\tPackage '` lines under each `[PASS]`/`[FAIL] - ` line. Attempt 1 traced this to arch-go v1.7.0 `internal/reports/display_rules.go`; attempt 2 did not change the parse. | holds |
| Exit 2 when rule lines don't number `Total Rules` | line 135, string comparison; suite case "rule lines fewer than Total Rules"; probe for one more | holds |
| Every tool error is a refusal (attempt 1 F1, N1) | lines 85-120; suite shim cases for grep, awk, sed; probes above | holds |
| Offline suite with a stub docker, spec step 2's cases, in `make script-test` | `scripts/tests/arch-check.test.sh` (clean, no package, missing rule line, failing rule, coloured, count 7, no Total Rules, no output, three shims); `Makefile` `script-test` | holds |
| CI proof: planted typo fails Architecture; restored tree passes | [run 47623115573](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623115573) at `f680b3a`: failure; [run 47623415592](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623415592) at `88c7b22`: success; head Architecture job ([run 47660436733](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47660436733)) logs `arch-check: PASS (8 rules)` | holds |
| `shouldNotDependsOn` out of scope | header line 29, `docs/standards/GO.md`, PR Trade-offs | holds |
| Header and CONTRIBUTING updated | `scripts/arch-check.sh` lines 24-29; `CONTRIBUTING.md` §Dependency Rule | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | arch-check refuses a rule matching no package | `scripts/arch-check.sh` at `4781bf1`; suite; probes above; CI run 47623115573 | yes |
| 2 | Offline suite in `make script-test`; typo proof run linked | `Makefile`; CI `script-test` at `4781bf1` 11/0; the PR body links run 47623115573 | yes |
| D | Documents: script header, `CONTRIBUTING.md` (and `docs/standards/GO.md`, not listed) | Header lines 24-29, `CONTRIBUTING.md` §Dependency Rule and `docs/standards/GO.md` §Architectural enforcement each say a rule whose `package` pattern matches no package is refused and `shouldNotDependsOn` isn't checked. Each matches the code at `4781bf1`. | yes |

Measurement plan row 1 (exit on the `evnets` typo, 0 to 2): 2 in CI at `f680b3a`, and 2 on `no-package.log` in the suite at head.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | no | Each claim links a commit, run, file or the issue. The two local red runs carry counted `(no link: a local run, recorded in the work item)` escapes, and this review reran both. One link points at a run on a later commit (N4). |

## Known failure classes

| Class | Hit? | Where |
|---|---|---|
| K1 Fail closed on missing, unreadable or unexpected input | no | Missing log or rc, no `Total Rules`, 0 rules, wrong count, rule-line mismatch, a missing or non-numeric `EMPTY`, a non-numeric rc: each refuses (probes above). The new "could not count" branch has no suite case (N7). |
| K2 `make` inherits `MAKEFLAGS` | no | The script doesn't call make; the `Makefile` line only lists the suite. |
| K3 A failed step stops what follows | no (fixed) | Each tool step in the new code has an explicit `\|\| exit 2`; the copy with `set -e` removed still refuses (probe above). The `cat` calls on lines 82 and 84 predate this PR and rely on errexit (N8). |
| K4 Check after the thing exists | no | The parse reads `arch-go.log` after the container ran and after the existence check. |
| K5 `$()` in values passed to make | no | n/a |

## Public-artifact check

`scripts/public-artifact-check.sh`, with the operator's deny file:

- PR #123 body: `clean (1 input(s), 17 patterns)`.
- Issue #112 body and its two comments (7453681798, 7453855986): `clean (2 input(s), 17 patterns)`.
- PR #123 has no conversation comments.

`scripts/pr-body-check.sh` on the body: `PASS` (2 counted escapes). `scripts/adr-amendment-check.sh origin/main 4781bf1`: `no ADR changed`.

The committed attempt-1 file `docs/work/112/review.md` fails the same check on line 53. That is a false positive: the colour-strip regex it quotes holds two adjacent opening brackets, which the check reads as a wiki-link. It is not a vault reference (N9).

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 (attempt 1) | important | A grep error in the empty-rule decision passed a rule matching no package. | Fixed in `4781bf1`: no grep, awk decides, every tool step has `\|\| exit 2`, bash refuses a missing or malformed count. Suite shim cases plus the probes in "Is attempt 1's F1 fixed?". | closed |

## Nice-to-have

| # | Finding | Evidence |
|---|---|---|
| N1 (attempt 1) | A failing sed or awk exited through errexit with no message. | Fixed in `4781bf1`: `could not read arch-go's report (exit N)`, exit 2; suite awk and sed shim cases. Closed. |
| N2 (attempt 1, open) | `coloured.log` puts the colour reset before the newline. fatih/color writes it after, so real coloured lines begin with a reset code. The strip handles both shapes. | unchanged in attempt 2 |
| N3 (attempt 1, open) | A pattern containing `'` is truncated in the refusal message (detection unaffected; Go import paths can't contain `'`). | unchanged |
| N4 (attempt 1, open) | PR body: "Green 7495df5 ... CI's `script-test` job ran it" links [run 47623415583](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623415583), which ran at `88c7b22`, not `7495df5`. The head's script-test is [run 47660436721](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47660436721); the body links only the generic checks tab for it. | `gh run view 47623415583 --json headSha` gives `88c7b22` |
| N5 (attempt 1, open) | `docs/standards/GO.md` is outside the context packet's predicted set and the spec's Documents row. The change is correct and needed. | `8633ff3:docs/standards/GO.md` §Architectural enforcement |
| N6 (attempt 1, open) | The stub docker always exits 0, so the container-failed path (exit 3, "the container exited N"), which predates this PR, has no case. | `scripts/tests/arch-check.test.sh` stub |
| N7 | The new refusal "could not count the rules matching no package" (lines 131-134) has no suite case. The grep shim case is now only a regression guard, since the script calls no grep. An awk shim that exits 0 and prints `RULES 8` alone, or `EMPTY x`, would pin the branch. | probes above: both refuse |
| N8 | `cat "${work}/arch-go.log"` and `arch_rc="$(cat "${work}/rc")"` (lines 82, 84, unchanged from `main`) rely on errexit. A failing `cat` exits with cat's own status and no message, which can be 1, the code for "a layer rule is broken". It never passes. | `cat` shim exiting 2: exit 2, no `arch-check:` line |
| N9 | Attempt 1's committed `docs/work/112/review.md` line 53 trips `public-artifact-check.sh` (false positive on the quoted regex's brackets). A later run of the check over the work item's files would fail on it. Rewording the cell, for example describing the strip instead of quoting it, would clear it. | the check's output: `review.md:53: matches /\[\[/` |
| N10 | `failing.log` is internally inconsistent. Its summary table says 8 passed and 0 failed with `COMPLIANCE RATE 100%`, while `Succeeded: 7`, `Failed: 1`. The script reads neither, so the case is unaffected. | `scripts/tests/fixtures/arch-check/failing.log` |

## Raise the bar (not blocking)

- A misspelt pattern that still matches some package (too broad or too narrow) passes. Printing each rule's package count on the PASS line, or comparing against an expected count per rule, would make drift visible.
- When `ARCH_GO_VERSION` is bumped, regenerate `clean.log` from the real run in the same PR. The header could say so next to the pin.
- `make script-test` could also run the suite under bash 3.2 on macOS developers' machines. The probes show it works today, but nothing pins it.

## Gate

- [ ] `review.md` committed on the PR head (not done by this reviewer: read-only toward the repo)
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [x] Public-artifact check passes on the PR body and the work item's tracker comments; PR-body check passes; ADR amendment check passes (no ADR changed)
- [x] Head green before this commit: [CI run 47660436733](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47660436733) and the companion workflows, 22/22 checks pass on `4781bf1`. To recheck after `review.md` is committed.

**Verdict: PASS.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 2 of PR #123 against #112: F1 and N1 closed, no critical or important findings. |
