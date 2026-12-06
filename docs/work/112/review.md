---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#112
created: 2026-12-06
---

# Work item #112: review against the ticket

**Spec source:** issue [#112](https://github.com/ae-lexs/realtime-messaging-platform/issues/112) and its decision comment ([issuecomment-7453681798](https://github.com/ae-lexs/realtime-messaging-platform/issues/112#issuecomment-7453681798)), spec `docs/work/112/spec.md`, context packet `docs/work/112/context.md`. **Diff:** PR [#123](https://github.com/ae-lexs/realtime-messaging-platform/pull/123), `8633ff3...88c7b22`.
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, context packet, issue, diff, PR body and CI, arch-go v1.7.0 source. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, all seven, plus rollback criteria. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. Scope cites the issue; the method, the test approach and the appetite are agent decisions cited to [issuecomment-7453681798](https://github.com/ae-lexs/realtime-messaging-platform/issues/112#issuecomment-7453681798). None left open. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Gap: the Documents row and the context packet's file prediction (Pn) and documentation-gap table name the script header and `CONTRIBUTING.md` only. `docs/standards/GO.md` at `8633ff3` also said "the count does not catch a misspelt package pattern (#112)" and had to change. The diff does change it (correctly), so this is a spec gap, not a diff defect (N5). |

**Grade:** usable with the gap above.

## Diff stat

`git diff --stat 8633ff3...88c7b22`: 10 files, +358 / -5.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Check | `scripts/arch-check.sh` (+34/-5) | yes |
| Suite | `scripts/tests/arch-check.test.sh` (+60), `scripts/tests/fixtures/arch-check/{clean,coloured,failing,missing-rule-line,no-package}.log` | yes |
| Make | `Makefile` (+1, `script-test` runs the suite) | yes |
| Docs | `CONTRIBUTING.md` (+1/-1) | yes |
| Docs | `docs/standards/GO.md` (+1/-1) | no: not in Pn, but required (its old sentence went stale); N5 |
| Proof | `arch-go.yml` changed in `f680b3a`, restored in `88c7b22`; net zero in the diff | yes |

Nothing in `internal/` or `cmd/`.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `388b6bd` | Rerun by this reviewer: `388b6bd`'s tree, whose `scripts/arch-check.sh` is byte-identical to `8633ff3`'s. Suite result `6 passed, 2 failed`, exit 1. The two failures are "a rule matching no package is refused" (want 2, got 0, `arch-check: PASS (8 rules)`) and "rule lines fewer than Total Rules is refused" (want 2, got 0). The PR body states the same ("no link: a local run"). | yes, `388b6bd` precedes green `7495df5` |

At head `88c7b22` the suite is `8 passed, 0 failed`. The reviewer also ran it under macOS BSD awk (version 20200816), Debian bookworm mawk and gawk: 8/0 each time. CI [`script-test`](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623415583) at head: pass.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| Refuse (exit 2, own message) a rule whose `package` matches nothing | `scripts/arch-check.sh` lines 98-122: awk counts the `\tPackage '` lines under each `[PASS]`/`[FAIL] - ` line and names each rule with none (exit 2). The reviewer ran the real check (Docker, arch-go v1.7.0) on `f680b3a`'s tree: exit 2, `the rule for '**.internal.evnets.**' matches no package`, while arch-go printed `Compliance: 100% (PASS)`. | holds, with one fail-open path when `grep` errors (F1) |
| Find a rule's packages from arch-go's own report | arch-go v1.7.0 `internal/reports/display_rules.go`: `displayDetails` prints `printRuleStatus` (`[PASS] - %s` / `[FAIL] - %s`), then `printPackagesDetails` (one `\tPackage '%s' passes|fails` per matched package; detail lines are `\t\t%s`). All four rule types (contents, dependencies, functions, naming) go through the same two functions, so a Package line can't be attributed to another rule. The `\t\t` detail lines are not counted, and the awk prefix match is generic, so rule lines of any type are counted. `dependencies.CheckRule` appends a `Verification` only for a package the pattern matches, so zero matches means zero Package lines. | holds |
| Exit 2 when the number of rule lines isn't `Total Rules` (fail closed on a format change) | `scripts/arch-check.sh` lines 112-116, string comparison of the awk `RULES n` with `Total Rules`. Covers fewer and more. | holds |
| Colour codes stripped | `sed $'s/\x1b\\[[0-9;]*m//g'`. fatih/color v1.18.0 `Color.Printf` writes the reset *after* the format's trailing newline, so real coloured lines begin `ESC[0mESC[32m`. The reviewer built that real shape from `clean.log` and `no-package.log`: PASS and exit 2 respectively. In practice colour is off: arch-go's stdout is a file, and fatih sets `NoColor` when stdout isn't a TTY. The real head run has no ESC bytes. | holds (fixture shape: N2) |
| CRLF | Reviewer probe: CRLF versions of `clean.log` and `no-package.log` give PASS and exit 2 respectively. | holds |
| Apostrophe in a pattern | Detection unaffected. The named pattern is truncated at the first `'` (probe: `'**.internal.ev'nets.**'` reported as `'**.internal.ev'`). | holds (cosmetic, N3) |
| Offline suite with a stub docker, cases as listed in spec step 2, in `make script-test` | `scripts/tests/arch-check.test.sh`: clean, no-package, missing rule line, failing rule (exit 1), coloured, count 7, no Total Rules, no output; `Makefile` `script-test`. `clean.log` is identical to the reviewer's real arch-go output at head. | holds |
| Stub mirrors the real `docker run` contract | The stub finds `-v <dir>:/out` exactly as the script passes `-v "${work}:/out"`, writes `arch-go.log` and `rc` (newline-terminated, like `echo "$?"`), and exits 0 like a container whose arch-go ran. It exits 99 when no `/out` mount is passed, so a changed mount fails the cases. It doesn't model a non-zero container exit (the pre-existing exit-3 path). | holds (N6) |
| CI proof: planted typo fails Architecture; restored head passes | [Run 47623115573](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623115573) at `f680b3a`: only Architecture (and the CI Passed aggregate) failed, log `arch-check: FAILED CLOSED, the rule for '**.internal.evnets.**' matches no package`. [Run 47623415592](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623415592) at `88c7b22`: Architecture `arch-check: PASS (8 rules)`. | holds |
| `shouldNotDependsOn` out of scope | Header line 29, GO.md, PR Trade-offs | holds |
| Header and CONTRIBUTING updated | `scripts/arch-check.sh` lines 24-29; `CONTRIBUTING.md` §Dependency Rule | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | arch-check refuses a rule matching no package | `scripts/arch-check.sh` at `88c7b22`; real run on `f680b3a`'s tree exits 2; CI run 47623115573 | yes, except F1's fail-open path |
| 2 | Offline suite in `make script-test`; typo proof run linked | `Makefile` `script-test`; suite 8/0; the PR body links run 47623115573 | yes |
| D | Documents: script header, `CONTRIBUTING.md` (and `docs/standards/GO.md`, not listed) | Header lines 24-29, `CONTRIBUTING.md` line 160 and `docs/standards/GO.md` §Architectural enforcement all say a rule whose `package` matches no package is refused and `shouldNotDependsOn` isn't checked. Each matches the code. | yes |

Measurement plan row 1 (exit on the `evnets` typo, 0 → 2): observed 2 in the reviewer's real run and FAILED CLOSED in CI.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | no (minor) | Every section's claims link to a commit, run, file or issue. The red run carries a counted `(no link: a local run ...)`. Two small imprecisions are in N4. |

## Known failure classes

| Class | Hit? | Where |
|---|---|---|
| K1 Fail closed on missing/unexpected input | partly | Missing log, missing rc, no `Total Rules`, 0 rules, wrong count, rule-line count mismatch and a non-numeric rc all refuse, and the suite covers all but the last. The miss is a tool error read as "nothing found" (F1). |
| K2 `make` inherits `MAKEFLAGS` | no | The script doesn't call make; the `Makefile` line only lists the suite. |
| K3 A failed step stops what follows | **yes (F1)** | `if grep -qv '^RULES ' <<<"${empty}"` (line 117): errexit is off inside an `if` condition, so a `grep` error (exit 2) reads as "no rule is empty", and the script goes on to `case "${arch_rc}"` and exits 0. The awk/sed step is robust even with errexit removed (empty output gives `0 rule line(s)`, exit 2). Under errexit, though, it exits with awk's own status and no message (N1). |
| K4 Check after the thing exists | no | The check reads `arch-go.log` after the container and the existence check. |
| K5 `$()` in values passed to make | no | n/a |

## Public-artifact check

`scripts/public-artifact-check.sh` (with the operator's deny file) on the PR #123 body and on issue #112's body and comment: `clean (2 input(s), 17 patterns)`. The PR body cites only commits, runs, issue links and repo files at `88c7b22`. No local paths and no wiki-links.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | **One path exits 0 when a rule matched nothing.** The decision that a rule is empty is `if grep -qv '^RULES ' <<<"${empty}"`. Inside an `if`, errexit is off, and `grep` returns 2 on an error, so an error is read as "no empty rule" and the script falls through to the `arch_rc` case, exiting 0. This is the K3 pattern exactly ("don't rely on `set -e`, which is off inside conditions"). It is also K1's "treat the error as a refusal". Likelihood is low (grep over a here-string of a few lines), but the check exists to be fail-closed and the fix is small. | K3's own test: a shim `grep` that exits 2, first on PATH beside the suite's stub docker, with `no-package.log` gives `arch-check: PASS (8 rules)`, exit 0. Fix: let awk decide, e.g. print the empty patterns and an `EMPTY <n>` line in `END`, and refuse unless `EMPTY` is exactly `0`; or capture grep's status explicitly (0 = list and exit 2, 1 = none, anything else = exit 2 with its own message). Add a suite case with a failing `grep` shim. | open |

## Nice-to-have

| # | Finding | Evidence |
|---|---|---|
| N1 | When sed or awk fails, the script exits through errexit with awk's own status and no message. With a failing awk shim that is exit 1, the code that means "a layer rule is broken". | Shim `awk` exiting 1: exit 1. Add `\|\| { echo "arch-check: FAILED CLOSED, could not parse arch-go's report" >&2; exit 2; }`. |
| N2 | `coloured.log` puts `ESC[0m` before the newline, but fatih/color v1.18.0 writes it after the newline (`Color.Printf`: `Set`, `Fprintf(format)`, deferred `unset`), so real lines start `ESC[0mESC[32m`. The strip handles both, but the fixture isn't the real shape. | fatih/color v1.18.0 `color.go` `Printf`; reviewer probe with the real shape passes |
| N3 | A pattern containing `'` is truncated in the refusal message (detection unaffected). Go import paths can't contain `'`, so this is cosmetic. | probe: `'**.internal.ev'nets.**'` reported as `'**.internal.ev'` |
| N4 | PR body precision. The `script-test` run [47623115070](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623115070), linked beside "Green 7495df5", ran at `f680b3a`. The suite is the same, and the head run [47623415583](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623415583) is the better link. "The head's Architecture job passes with 8 rules" could link [run 47623415592](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623415592). | `gh run view` headSha |
| N5 | `docs/standards/GO.md` changed outside the context packet's predicted set and the spec's Documents row. The change is correct and needed; the context stage missed the stale sentence. | `8633ff3:docs/standards/GO.md` §Architectural enforcement |
| N6 | The stub always exits 0, so the container-failed path (exit 3 from a failed copy or install, "the container exited N") has no case. That path predates this PR. | `scripts/tests/arch-check.test.sh` stub |

## Raise the bar (not blocking)

- A misspelt pattern that still matches *some* package (too broad or too narrow, e.g. `**.internal.*.app**`) passes. Comparing each rule's matched set with an expected list, or at least printing per-rule counts in the PASS line, would make drift visible.
- The suite could add a case for more rule lines than `Total Rules` and for a non-numeric `rc`. Both refuse today but aren't pinned.
- When arch-go is bumped, regenerate `clean.log` from the real run in the same PR. The header could say so next to `ARCH_GO_VERSION`.

## Gate

- [ ] `review.md` committed on the PR head (not done by this reviewer: read-only)
- [ ] No open critical or important findings: F1 open
- [x] Every document in the definition of done updated and matching the code
- [x] Head green: [CI run 47623415592](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47623415592), 22/22 checks pass on `88c7b22`

**Verdict: FAIL** (F1, important).

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #123 against #112. |
