---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#157
created: 2026-12-12
---

# Work item 157: review against the ticket

<!--
Review template v0.3 (v0.3: every instance of each kind of finding in one pass, #125). Lives at docs/work/157/review.md and is committed to the
Frontmatter: checked against schemas/review.schema.yaml (standards/artifacts.md).
Create the file with /factory-new (scripts/factory-new.sh review OWNER/REPO#N),
never by hand.
PR head before the merge (stages/review.md). Shape taken from RMP
docs/work/34/review.md and the review cycle on RMP #40 (attempt 1 failed
and went back to execute, so the Attempt field exists).

Rules:
- The reviewer is given the spec (the ticket) and the diff. State what else it saw.
- Every result cites a path, a commit, a check run or a command.
- Severity: critical (wrong or unsafe; blocks), important (a ticket promise not
  kept, a weakened check, a document not updated; blocks), nice-to-have (does not block).
- "Raise the bar" is separate: improvements beyond the ticket, never blocking.
-->

**Spec source:** `docs/work/157/spec.md` (spec `schema_version: 1`). **Diff:** PR #158, `main...eb76093` (base `359b3ea`).
**Reviewer:** fresh-context Claude subagent, 2026-12-12. Context given: the spec, the diff and the PR body (first version); a read-only worktree of `eb76093`. It ran the fixture suite and the check on macOS and in the `rmp-wt-157-toolbox` image (GNU grep; `LC_ALL=C` and `C.UTF-8`), wrote probe fixtures in its own scratch folder, and opened every PR-body link. PR-body re-check after the body fix: a second fresh subagent given the spec, the diff and the revised body (see Gate). **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: rows 1-2 cite Alexis's run prompt recorded on #155 (issuecomment-7655931428); row 3 cites the check's own rule |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes |

**Grade:** usable as is. Gaps noted, not a send-back: the evidence table defers to context.md; "PR: none yet" is stale (PR #158); DoD 1's logs live with the work item, not in the diff (reproduced by the reviewer instead).

## Diff stat

| Area | Files | Inside the predicted set? |
|---|---|---|
| Check | `scripts/claude-md-check.sh` (+19/-5) | yes (context P4) |
| Tests | `scripts/tests/claude-md-check.test.sh`, 5 fixture folders (11 files) | yes |
| Docs | `CONTRIBUTING.md` (1 line) | yes |
| Not touched | `CLAUDE.md`, `Makefile`, `.github/` | yes |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `02dd768` | `docs/work/157/red-execute-1.log`: 34 passed, 9 failed (the 8 new fixture cases exit 0 on `main`'s check; no fifth grep to fail); reproduced by the reviewer; public proof https://github.com/ae-lexs/realtime-messaging-platform/issues/157#issuecomment-7656188701 | yes (`eb76093` follows) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| The five shapes exit 0 on `main` | `359b3ea:scripts/claude-md-check.sh` on `html-block`, `html-split`, `img-split`, `import-big`, `import-missing` | holds |
| Each is refused at the head, on its line | `scripts/claude-md-check.sh:91-104`; test `:61-68` | holds (exit 1 each) |
| Read error at the new grep fails closed | test `:108` (calls 1-5); stub failing at call 4 → exit 2 "FAILED CLOSED" | holds |
| Live CLAUDE.md still passes | 1,524 B, 7 repo links, 0 refused | holds |
| Every existing fixture keeps its result | exit codes unchanged; `angle` gains a second refusal (N1) | holds for exit codes |
| Green: 43/0 host; 42/0 + 1 SKIP (root) in the toolbox | suite | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Red then green; suite and CI green | `02dd768` 34/9, `eb76093` 43/0; 22/22 checks on `eb76093` (https://github.com/ae-lexs/realtime-messaging-platform/commit/eb760930668ca57818d927ab5c63d9c0bad390ca/checks) | yes |
| 2 | Every PR-body claim links its source | first body: N2-N4 slips; fixed in the body (no commit) and re-checked fresh (Gate) | yes, after the body fix |
| D | Documents: `CONTRIBUTING.md` L577; script header L22-L30 | both name the two rules and match the code | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go in the diff |
| L2 Every PR-body claim links its source and holds | yes, in the first body (N2, N3, N4) | PR body Why, Trade-offs, Rollout; fixed |

ADR amendment check: `adr-amendment-check.sh 359b3ea eb76093`: no ADR changed. Public-artifact check: clean on the PR body and every #157 comment and body edit (each sent through `tracker-gh.sh`).

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | `angle` fixture `[b](<a.md>)` now also gets "an HTML link" (`<a` matches `<a.md>`): 1 → 2 refused, exit unchanged; contradicts "no result changes" | head vs `main` output diff on `fixtures/angle` | stated in the PR body's Trade-offs (body fix) |
| N2 | nice-to-have (L2) | The four Rollout bullets cited #157, which did not hold them | `gh issue view 157 --json body` | #157 body gains "Rollout and verification"; PR body links it |
| N3 | nice-to-have (L2) | "Scope is fixed there" cited the #155 decision comment, which states no scope | issuecomment-7655931428 | cites #157 Decision row 1 |
| N4 | nice-to-have (L2) | The false-refusal list cited header L22-L30, which names only email addresses; #155 review links had no line anchors | `sed -n 22,30p scripts/claude-md-check.sh` | cites #157 Decision row 3; anchors `#L83`, `#L84` |
| N5 | nice-to-have | Test header L11-L12 wraps "repeated, and" alone; L95 past 80 columns | test file | list |
| P1 | pre-existing, nice-to-have; safety yes (fail-open), in class no | GNU grep in a UTF-8 locale suppresses a line with an invalid UTF-8 byte ("binary file matches", exit 0): a Latin-1 line holding `@CONTRIBUTING.md` or `<a href="gone.md">` passes; `main` does the same for HTML. Needs non-UTF-8 bytes, which the factory does not produce. macOS fails closed | toolbox `LC_ALL=C.UTF-8` on Latin-1 probes: rc 0, `main` rc 0; `LC_ALL=C`: rc 1 | list (no follow-up issue: out of class, and #157 is itself #155's one follow-up) |
| R1 | nice-to-have (L2) | Trade-offs cites #157 Decision row 3 for four false refusals; row 3 names email, `<abbr>` and a line ending in `src`; the `@word`, code-span and `href` cases are in the spec only. All four probed true (rc 1) | issue #157 body; probes | list |
| R2 | nice-to-have (L2) | "reproduced in the red proof" follows "forces 49,895 bytes"; the red proof reproduces the 46 B file passing, with a stand-in CONTRIBUTING.md, so the 49,895 B figure rests on #155 review F1 (linked) and `wc -c` on `main` | issuecomment-7656188701 | list |
| I1 | info | `eb76093` lists one failed `assignee-check` (run 49001993094, before assignment), superseded by a success (49002073275) | `gh run list --commit eb76093` | none |

No critical or important findings. Out of scope, not findings: `srcset=`, `<video poster=`, `<object data=` (predate this PR, outside (b)). Probes refused as they should be: `@~/…`, `(@x)`, backticked and fenced `@`, tab, CRLF, list, blockquote, NBSP before `@`; uppercase `<A`⏎`HREF`; `<iframe`⏎`src`⏎`=`, `<link`/`<area`⏎`href`, `xlink:href`⏎`=`.

**Verdict: PASS** under the landing condition: nothing critical, no in-class safety finding.

## Raise the bar (not blocking)

- Run the greps under `LC_ALL=C` (P1).
- Pin the total refusal count in each fixture expectation (N1).
- A fixture for a split attribute on a tag other than `<a`/`<img`, plus uppercase and CRLF variants.
- Make the spec public when the PR body cites it.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [x] PR body re-checked fresh after the body fix: a second fresh subagent opened every link (26 claim items): **L2: PASS**, no claim false or unsupported. Two nice-to-haves, listed as R1, R2 below
- [ ] Head still green after this commit: <check run link>

## Changelog

| Date | Change |
|---|---|
| 2026-12-12 | Review attempt 1 of PR #158 against #157. |
