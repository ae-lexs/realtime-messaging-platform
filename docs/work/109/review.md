---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#109
created: 2026-12-06
---

# Work item #109: review against the ticket

**Spec source:** `docs/work/109/spec.md` (spec template v0.1), issue https://github.com/ae-lexs/realtime-messaging-platform/issues/109 and its decision comment https://github.com/ae-lexs/realtime-messaging-platform/issues/109#issuecomment-7453458166. **Diff:** PR https://github.com/ae-lexs/realtime-messaging-platform/pull/122, `9f2f1cf...a09e061`.
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, context packet (`docs/work/109/context.md`), issue with comments, diff, PR title/body, CI checks, factory review template, lenses, known failure classes K1-K5 and the public-artifact standard. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes, all seven, plus rollback criteria |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: intent cited to #109; "how far" (presence only) and appetite cited to the agent's decision on #109 (issuecomment-7453458166); none open |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: items 1, 2 and D, all pre-merge, each naming an artifact |

**Grade:** usable as is. One small gap: solution step 2 names only `good.md` as the fixture to change; the execute stage found 13 more fixtures needing the same edit (see Claims). The context packet's predicted file set covered the whole fixture folder, so this stayed inside scope.

## Diff stat

`git diff --stat 9f2f1cf...a09e061`: 20 files, +39 / -18.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Check | `scripts/pr_body_check.py` (+2/-1), `scripts/pr-body-check.sh` (header, 1 line) | yes |
| Tests | `scripts/tests/pr-body-check.test.sh` (+1 case); `scripts/tests/fixtures/pr-body/unlinked-trade-off.md` (new); 14 existing fixtures, one line each | yes |
| Docs | `CONTRIBUTING.md` (line 364), `.github/pull_request_template.md` (Trade-offs prompt) | yes |
| `internal/`, `cmd/`, `terraform/` | none | yes (prediction Pn holds) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `717f154` | Reproduced by the reviewer: `main`'s tree at `9f2f1cf` with `717f154`'s `scripts/tests/` laid over it; `scripts/tests/pr-body-check.test.sh` prints `FAIL an unlinked Trade-offs item fails (#109) want=1 got=0`, then `31 passed, 1 failed`. `main`'s `scripts/pr_body_check.py` on the new fixture prints `pr-body-check: PASS` (prediction P1, "before" half) | yes: `717f154` (01:08:46) precedes `d04450e` (01:09:12) |

Intermediate commits, run by the reviewer: `d04450e` is 30 passed, 2 failed (`a bare #N is a link` and `items inside HTML comments are ignored`, both expected-pass cases whose fixtures still held "An item here needs no link" under Trade-offs); `488553a` and `a09e061` are 32 passed, 0 failed. See N1.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| `CLAIM_SECTIONS` gains "Trade-offs"; docstring updated | `scripts/pr_body_check.py` line 30 (`CLAIM_SECTIONS`), line 23 (docstring) | holds |
| `unlinked-trade-off.md` fails | `scripts/tests/fixtures/pr-body/unlinked-trade-off.md`; case at `scripts/tests/pr-body-check.test.sh` line 36 asserts exit 1 and `line 15: claim item has no link (## Trade-offs)`. The fixture produces exactly one problem, that line (reviewer run) | holds |
| `good.md`'s Trade-offs item gains a link | `scripts/tests/fixtures/pr-body/good.md` line 19 | holds |
| Docs: script header, `CONTRIBUTING.md:364`, the template's Trade-offs prompt | `scripts/pr-body-check.sh` line 4; `CONTRIBUTING.md` line 364; `.github/pull_request_template.md` line 15 | holds |
| Out of scope: resolving links, right-kind links | no network code added; check stays standard library only (`scripts/pr_body_check.py` imports `re`, `sys`) | holds |
| Existing 31 cases still pass | reviewer run at `a09e061`: 32 passed, 0 failed; CI `pr-body-check` job on `a09e061`: "32 passed, 0 failed" (https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47621557064/job/145993563294) | holds |
| Measurement plan: claim sections go from three to four | `CLAIM_SECTIONS` holds four entries; the template check (`main()`, the `for c in CLAIM_SECTIONS` loop) now also refuses a template without `## Trade-offs` (exit 2) | holds |

**Each failing fixture fails for its named reason only.** The reviewer ran `scripts/pr_body_check.py` at `a09e061` on every fixture under `scripts/tests/fixtures/pr-body/`. Every fixture a case expects to fail reports exactly one problem, the one its case names (`backticked-sha`, `empty-reason-escape`, `empty-section`, `fenced-heading`, `missing-how-tested`, `missing-rollout`, `missing-trade-offs`, `missing-what`, `missing-why`, `out-of-order`, `placeholder-only`, `unlinked-claim`, `unlinked-trade-off`). The one exception, `pr79.md`, is a verbatim real body that already reported 5 problems at `9f2f1cf` and now reports 7. Its case asserts the distinct text `missing heading: ## Rollout and verification`, which no link problem can satisfy, so the case still discriminates. `a09e061` closes the real risk: with Trade-offs a claim section, `backticked-sha` and `empty-reason-escape` would have passed on the generic `claim item has no link` text from the old Trade-offs line even if the rule under test broke. The expected-pass fixtures (`good`, `issue-ref-only`, `commented-item`) pass. The `variant` cases built from `good.md` fail only on the substituted item, because `good.md` now passes clean.

**Not a weakening.** No case was removed, and no expected exit code or text changed. Fixture edits only turn a then-unchecked Trade-offs line into a linked one. The check gains a section and a fail-closed template requirement.

**The PR body passes the new rule.** `scripts/pr_body_check.py` at `a09e061` on the current body of #122 prints `1 '(no link: …)' escape(s)` and `PASS`, and so does the CI step "The PR body follows the template" in the same run. Both Trade-offs items carry links.

**Every doc mention updated.** `git grep` at `a09e061` for the claim sections ("claim item", "claim section", "How Tested", `CLAIM_SECTIONS`, "needs no link", outside fixtures) finds: `CONTRIBUTING.md:364` (updated), `scripts/pr-body-check.sh:3-4` (updated), the docstring of `scripts/pr_body_check.py` (refers to `CLAIM_SECTIONS` by name, plus the new #109 line), and `.github/workflows/pr-body.yaml:3`, which says "every claim item" without listing sections, so it is still correct. `docs/work/84/review.md` is a historical record and stays as it is. No stale three-section list remains. The factory's `templates/pr.md`, `stages/` and `standards/` do not list the sections.

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Trade-offs items need a link or escape | `scripts/pr_body_check.py` `CLAIM_SECTIONS`; the escape path (`ESCAPE`) is the same for every claim section | yes |
| 2 | Fixture proves it, red then green | red `717f154` (31/1, reproduced); green at `488553a`/`a09e061` (32/0, reproduced and in CI run 47621557064) | yes |
| D | Documents: CONTRIBUTING.md, the script header and the template prompt say Trade-offs needs links | `CONTRIBUTING.md` line 364; `scripts/pr-body-check.sh` line 4; `.github/pull_request_template.md` line 15 ("each linked to its decision or evidence, or ending with "(no link: <reason>)""). Each matches the code | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | no | every claim item in the body of #122 links a commit, file at `a09e061`, issue or issue comment. The red-run count uses a counted escape with a reason. The "Suite 32 passed" sentence is backed by the linked commits and the named CI job |

**Known failure classes.**

| Class | Applies? | Result |
|---|---|---|
| K1 fail closed | yes, lightly | the template check now refuses (exit 2) a template without `## Trade-offs`, the same path as the other claim sections. No input is newly accepted |
| K2 `MAKEFLAGS` | no | no make invocation changed |
| K3 failed step stops what follows | no | no new step sequence |
| K4 check after the thing exists | no | ordering unchanged |
| K5 `$()` into make | no | no new make values (the workflow's existing `make pr-body-check BODY=...` is untouched) |

**Public-artifact check.** `scripts/public-artifact-check.sh` (factory) on the body of #122, with the operator's deny file: `clean (1 input(s), 17 patterns)`. The body cites only GitHub URLs, commits and repo files at `a09e061`.

**CI.** All 22 checks on #122 pass at `a09e061` (`gh pr checks 122`), including `pr-body-check` and `script-test`.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | `d04450e`'s commit message says "the suite passes 32/0", but at that commit the suite is 30 passed, 2 failed (`issue-ref-only.md` and `commented-item.md` still had an unlinked Trade-offs item). `488553a` fixed both. The PR body states this correctly ("two fixtures failed after the change"), but the commit labelled green was not green, and it would break `git bisect` on the script tests | reviewer run of `scripts/tests/pr-body-check.test.sh` on the `d04450e` tree | when squash-merging, write a merge message that doesn't carry the "32/0" line from `d04450e`. In the next run, run the full suite before writing a green commit's message |
| N2 | nice-to-have | `CONTRIBUTING.md:357`, the per-heading description of Trade-offs, still reads "alternatives considered, costs accepted, what is left open" with no mention of links, while the Rollout bullet (line 358) says "each linked to the spec". The rule at line 364 is correct, so this is a consistency gap, not a wrong statement | `CONTRIBUTING.md` lines 357-364 at `a09e061` | optional one-line follow-up |
| N3 | nice-to-have | The PR body says each fixture "fails for its own reason only". That holds for every synthetic fixture but not for `pr79.md`, a real body with 7 problems (5 before this PR). Its case still discriminates through its distinct expected text | reviewer run on `pr79.md` at `9f2f1cf` and `a09e061` | none needed; wording only |

No critical or important findings.

## Raise the bar (not blocking)

- Assert the problem count per failing case (for example, also grep `FAIL, 1 problem(s)` for the synthetic fixtures). `a09e061` enforced "one reason per fixture" by hand. A count assertion would make the next claim-section change fail loudly, instead of relying on a reviewer to notice that a generic "claim item has no link" text matches a second problem.
- Add a case for the existing fail-closed path "template missing a claim section" (exit 2), which now covers four sections and has no fixture.

## Gate

- [ ] `review.md` committed on the PR head (for the orchestrator to commit; this reviewer is read-only)
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [x] Head green at review: https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47621557064/job/145993563294 (`pr-body-check`, head `a09e061`). Re-check after the review commit

**Verdict: PASS.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #122 against #109. |
