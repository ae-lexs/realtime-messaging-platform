---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#87
created: 2026-12-06
---

# Work item 87: review against the ticket

<!--
Review template v0.2. Lives at docs/work/87/review.md and is committed to the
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

**Spec source:** issue #87, `docs/work/87/spec.md` (spec template v0.1), decisions issuecomment-7449398497, D3 note issuecomment-7449525296, DoD issuecomment-7449561353. **Diff:** PR #111, `main...ac6b6cd` (46148a1 red, ac6b6cd green), base 6da0765.
**Reviewer:** fresh-context subagent, 2026-12-06, given the spec, context packet, diff, PR body, DoD comment, lenses and the red/local logs; read-only worktree at the head and `gh` read calls. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present | Yes |
| Decisions cited | Yes: D1-D5 to issuecomment-7449398497 |
| Definition of done tagged, Documents row | Yes; stale after the D3 narrowing: Proposed solution 2 and Test plan row 4 (hook, gate-check), Measurement row 1 ("3 or 5"), header "PR: none yet" (N2) |

**Grade:** usable, with stale parts.

## Claims checked against the diff

| Claim | Where | Result |
|---|---|---|
| arch-go schema, deny only, compliance 100; rules match D2 (b) | `arch-go.yml:11-68@ac6b6cd` | holds |
| Script pins v1.7.0; fails closed on 0 rules, missing output, unexpected exit; never writes the tree | `scripts/arch-check.sh:23,29-36,39-85@ac6b6cd`; old-config run exit 2 | holds |
| `make lint-arch` calls the script; in `ci-local`, `ci-fast` | `Makefile:44-45,109,113@ac6b6cd` | holds |
| CI Architecture job runs `make lint-arch`, wired into CI Passed | `ci.yaml:29-41,277,283@ac6b6cd` | holds |
| Red proof in CI (domain rule) | job 145910081344 | holds |
| Head: 8 rules, 100%; required checks green | job 145910891799; `gh pr checks 111 --required` 18 pass | holds |
| K1-K5; bash 3.2 portability | `scripts/arch-check.sh` | holds |
| depguard in GO.md core table; no go-arch-lint left | `GO.md:285`; grep empty | holds |
| Every layer-enforcement doc line matches the code | `CONTRIBUTING.md:48` | fails (F1) |
| Test-file claim quotes its output | PR body How Tested | fails (F2) |
| Each rule shown failing on a plant, CI failing on each | spec §4, Test plan row 2, DoD 4 | fails (F3) |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | CONTRIBUTING still says the toolbox tools, arch-go included, are "all pinned" in `docker/dev.Dockerfile`; they are `@latest`. Row D names `:48` and context §6 names this gap | `CONTRIBUTING.md:48@ac6b6cd`; `dev.Dockerfile:16,26` | back to execute (new commit, fresh session) |
| F2 | important (L2) | Test-file bullet said "output quoted" with no output | PR body How Tested | fixed in the PR body without a commit (Rule 7 exception): both runs quoted (`[PASS] ... internal/domain' passes` with the external test plant; in-package plant leaves only the red plant's failure, 87%); link check re-run PASS |
| F3 | important | Spec promises each rule failing on a plant in CI; only the domain rule failed in CI, four kinds locally; the gateway, fanout and chatmgmt cross-service rules never shown | CI red log; `local-plants.log`; spec §4 | back to execute: plant every rule (8) in a CI red run, or amend the spec with the reason |
| N1 | nice-to-have | Cache volume comment says "local runs only"; CI mounts it too | `scripts/arch-check.sh:24` | attempt 2 |
| N2 | nice-to-have | Stale spec lines after D3 narrowing | spec.md | attempt 2 (no commit) |

## Raise the bar (not blocking)

- Assert the exact rule count (8), so a deleted rule or a pattern that matches nothing can't stay green (`scripts/arch-check.sh:77`).
- `lint-arch`, `lint-all` missing from `.PHONY` (pre-existing, `Makefile:5@6da0765`).
- `golang:1.26-bookworm` is a moving tag; "pinned image" overstates it (same as govulncheck).
- GO.md:272 claims golangci-lint is pinned (`@latest`); a note for #89.

## Gate

- [ ] review.md committed on the PR head (attempt failed)
- [ ] No open critical or important findings (F1, F3 open)
- [ ] Every document in the definition of done updated and matching the code (CONTRIBUTING.md:48)
- [x] Head green: https://github.com/ae-lexs/realtime-messaging-platform/pull/111/checks


## Attempt 2 (head 55745b1, fresh-context subagent given the spec and the diff)

Attempt 1 F1 (CONTRIBUTING:48) and F3 (8 rules failing in CI, job 145914857724) are fixed; the exact-count guard holds and fails closed.

### Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | The exact-count guard is said to catch a **misspelt** rule, and it doesn't. A misspelt package pattern is still counted as a rule. It matches no package, so it passes vacuously: the count stays 8, compliance 100%, exit 0, and the script prints `PASS`. The script header says "a deleted or misspelt rule gives fewer, so both are refusals", and the PR body's Trade-offs say "a deleted or misspelt rule can't stay green". Both claim more than the check does, the same class as attempt 1's F1. GO.md:327 ("fails closed when arch-go runs any number of rules other than the 8") is accurate. | `scripts/arch-check.sh:21-23@55745b1`; PR body, Trade-offs bullet 2. Scratch run (local): arch-go v1.7.0 in `golang:1.26-bookworm` on `git archive 55745b1`, with `arch-go.yml:65` changed to `"**.internal.evnets.**"`. Output: `[PASS] - Packages matching pattern '**.internal.evnets.**' ...` with no `Package` line under it, `Total Rules: 8`, `Compliance: 100% (PASS)`, rc 0. The unedited tree also gives 8 / 100% / rc 0 (23 `Package` lines vs 22). | open. Two ways to fix it: (a) narrow both texts to "a deleted or added rule"; or (b) also refuse a rule that matches no package (each rule header in arch-go's output must be followed by at least one `Package '...'` line), then keep the claim and plant a typo to prove it. |
| F2 | nice-to-have | CONTRIBUTING calls the layer rules "CI-enforced" / "CI-blocking" and says "all stages must pass before merge". At the head, Architecture is not a required context, so a red Architecture job doesn't block a merge. Spec DoD 3 and the PR's Trade-offs schedule the required context for after the merge (Alexis), so this isn't blocking. These lines stay false until that change is made. | CONTRIBUTING `:32,:162-166,:279,:536-541@55745b1`; `gh api repos/ae-lexs/realtime-messaging-platform/branches/main/protection/required_status_checks` lists 18 contexts, none of them Architecture | track the post-merge branch-protection change; if it is declined, reword these lines |
| F3 | nice-to-have | The count-guard evidence ran on the red tree. Both logs show `Compliance: 0% (FAIL)` with the 8 plants failing, and neither records an exit code, but the PR body says "exit 2". The case the guard exists for, a clean tree where arch-go exits 0 with the wrong count, isn't shown. The code handles it: the check at `:89` comes before the `arch_rc` case at `:93`. | `count7.log:5-36,60`, `count9.log:63,69`; `scripts/arch-check.sh:89-97@55745b1` | optional: rerun on the head tree and capture `; echo "exit=$?"` |

No critical findings. One important finding (F1).

### Raise the bar (not blocking)

- `rules` is compared with the bash `-eq`/`-ne` tests, which reads a leading zero as octal. A value like `08` would make both tests error out (false) and fall through to the `arch_rc` case. arch-go prints `%d`, so this is theoretical. A regex test against `^[1-9][0-9]*$` or `$((10#${rules}))` would make it fail closed by construction.
- The guard checks how many rules run, not which ones. Comparing the 8 rule-header patterns in arch-go's output with a list in the script (or a checksum of `arch-go.yml`'s `dependenciesRules`) would also catch a pattern that is edited but still matches something.
- Pin `golang:1.26-bookworm` by digest (the CI pull shows `sha256:ea47ee45...`). This sits next to #89.
- The `docker/toolbox.Dockerfile:42` comment "kubectl — pinned to the current stable release" contradicts CONTRIBUTING:48 ("the stable release of the day the image is built"). This predates the PR and isn't about arch-go.
- `docs/adr/ADR-019.md:10` still says layer rules are "enforced by `go-arch-lint` + `depguard`". The spec leaves it alone unless D1 (b) is chosen, so it's out of scope, but it is now the only live doc naming go-arch-lint.

### Disposition

- F1, PR-body half: fixed without a commit under the Rule 7 exception (Trade-offs now say "a deleted or added rule" and name the misspelt-pattern gap); F3: the PR body now says the count runs were on the red tree, with exit codes from the shell; link check re-run PASS.
- F1, script header half (`scripts/arch-check.sh:21-23`): needs a commit, so back to execute; attempt 3 of 3 in a fresh session.
- **Verdict: FAIL.**

## Attempt 3 (head 655c088, fresh-context subagent given the spec and the diff)

Attempt 2 F1 is fixed in `655c088`. The script header (`scripts/arch-check.sh:19-26`) and GO.md:327 now claim only what the count guard checks: a deleted rule gives fewer, an added one more. Both state the misspelt-pattern gap and point to #112, filed as the follow-up. Every DoD item is met: DoD 1 (local run: 8 rules, 100%, rc 0; Architecture job 145924469442 on 655c088 PASS), DoD 2 (`Makefile:44-45,109,113`), DoD 3, pre-merge part (`arch` job, also in `ci-passed.needs`), and DoD 4 (job 145914857724: `[FAIL]` on all 8 patterns). K1 holds: the reviewer ran an empty `arch-go.yml` (rc 2, no `Total Rules` line) and a schema-valid config with no rules (rc 2, 0 rules). K3 and K4 hold; K2 and K5 don't apply.

### Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | The PR body (What bullet 2, Trade-offs bullet 2) said "an added or deleted rule can't stay green". A deletion and an addition in one change keep the count at 8 and pass. | Reviewer scratch run on `git archive 655c088`: events rule removed, port rule duplicated, `internal/events/zz_plant.go` importing `internal/auth`. Output: `Total Rules: 8`, `arch-check: PASS (8 rules)`, rc 0 | Fixed without a commit under the Rule 7 exception: both bullets now say "a change in the number of rules can't stay green" and name the swap gap. Public check and link check PASS (`linkcheck-87-review-3.log`); fresh-context re-check PASS (every guard claim in the body scoped to the count; header and GO.md consistent) |
| N2 | nice-to-have | CONTRIBUTING (`:32, :162-166, :279, :541`) calls the layer rules CI-enforced, but Architecture is not a required context yet. A red Architecture job doesn't block a merge until an admin adds it. | `gh api .../branches/main/protection/required_status_checks`: 18 contexts, no Architecture. DoD 3 schedules this for after the merge | Open, for after the merge: Alexis adds Architecture as a required context (spec DoD 3) |

No critical or important findings.

### Raise the bar (not blocking)

- Guard the rule set's content, not only its count, for example with a checksum or structural assertion of `dependenciesRules`. One mechanism would catch a swap (N1), a target dropped from `shouldNotDependsOn`, and a misspelt pattern (#112).
- Make Architecture required right after the merge.
- Pin `GO_IMAGE` by digest, alongside the version-pinning item split from #89.

### Disposition

- **Verdict: PASS.** Stopped at the merge gate; Alexis merges.

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #111: FAIL on F1 (CONTRIBUTING pin claim), F2 (fixed in PR body), F3 (red proof covers 5 of 8 rules); back to execute. |
| 2026-12-06 | Review attempt 2 of PR #111 (head 55745b1): FAIL on F1 (script header claims the count guard catches a misspelt rule); F2, F3 nice-to-have; PR-body half of F1 and F3 fixed without a commit; back to execute. |
| 2026-12-06 | Review attempt 3 of PR #111 (head 655c088): PASS. N1 (PR body swap overclaim) fixed without a commit, fresh re-check PASS; N2 (Architecture required context) after merge. Stopped at the merge gate. |
