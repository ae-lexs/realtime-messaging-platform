---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#85
created: 2026-12-06
---

# Work item 85: review against the ticket

<!--
Review template v0.2. Lives at docs/work/85/review.md and is committed to the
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

**Spec source:** issue #85, `docs/work/85/spec.md` (spec template v0.1), decisions issuecomment-7448472636, DoD issuecomment-7448634118. **Diff:** PR #110, `main...a27ffc5` (8b64c19 red, 55de710 green, a27ffc5 docs).
**Reviewer:** fresh-context subagent, 2026-12-06, given the spec, the diff, the PR body, the lenses and the attempt 1 review; read-only repo at the head and `gh` read calls. **Attempt:** 2 (attempt 1: FAIL on F1, head 55de710)

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present | Yes |
| Decisions cited | Yes: D1 (b), D2 (a), D3 to issuecomment-7448472636 |
| Definition of done tagged, Documents row | Yes; row D names CONTRIBUTING.md and GO.md; measurement and test plans updated for D1 (b) (attempt 1 F3) |

**Grade:** usable. Proposed solution step 6 still names only CONTRIBUTING.md (row D supersedes).

## Claims checked against the diff

| Claim | Where | Result |
|---|---|---|
| Five rules, v2 shape, folders per D1 (b) and D2 (a), test files covered by `$all` | `.golangci.yml:28,45-74@a27ffc5` | holds |
| Red: one bad import per rule; CI Go Lint fails with 5 depguard findings, one per rule | 8b64c19 `internal/domain/depguard_red.go`; job 145890287620 annotations | holds |
| Scratch file and red go.mod/go.sum lines gone at the head | `git diff 8b64c19 55de710 --stat` | holds |
| Grep targets and CI Firestore step removed, no references left | `git grep -E 'check-(firestore\|secretmanager)-boundary'` empty | holds |
| `make lint` and CI Go Lint both run `golangci-lint run ./...` | `Makefile:34-36`, `ci.yaml:85-86@a27ffc5` | holds |
| #88 rescoped | #88 issuecomment-7448479636 | holds |
| Every depguard claim in GO.md matches the config (F1) | `GO.md:175,227,298,327-331@a27ffc5`, whole-file grep | holds |
| Every depguard claim in CONTRIBUTING.md matches the config | `CONTRIBUTING.md:32,160,168-170,184,277@a27ffc5`, whole-file grep | holds |
| PR body: every claim linked (L2); no local or vault paths | link check PASS; public-artifact-check clean on the body | holds |
| Required checks green on the head: 18/18 | `gh pr checks 110 --required`; CI run 47590815663 (a27ffc5) | holds |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important (attempt 1) | GO.md described depguard as layer enforcement with a retired `internal/dynamo` example | `GO.md:175,227,298,329@55de710` | fixed in a27ffc5 |
| N1 | nice-to-have | How Tested linked the head's Go Lint, Unit Tests and Substrate Boundary jobs from run 47589110928 (55de710) | `gh api .../actions/runs/47589110928` head_sha 55de710 | fixed in the PR body, no commit: jobs 145896515907, 145896515901, 145896515802 (run 47590815663, head_sha a27ffc5); link check re-run PASS |
| N2 | nice-to-have | The DoD comment's Documents row names only CONTRIBUTING.md; spec row D also names GO.md | issuecomment-7448634118 vs spec DoD row D | open, not blocking |
| N3 | nice-to-have | GO.md lists depguard under "Strongly recommended (enabled)"; `.golangci.yml` enables it in the core group | `GO.md:298` vs `.golangci.yml:19,28@a27ffc5` | open, not blocking |

Out of scope, not new: CONTRIBUTING.md :32, :162-164, :277, :539 and GO.md :327 imply go-arch-lint runs in CI; no CI job runs it. Tracked on #87 (issuecomment-7448888114). This PR strengthens none of these claims.

## Raise the bar (not blocking)

- A `_test.go` bad import in the red proof, so "test files included" is shown.
- `run.build-tags: [integration]`: integration-tagged files escape depguard today.
- Repo-anchored globs instead of `!**/internal/redis/**`.

## Gate

- [x] review.md committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (CONTRIBUTING.md, GO.md)
- [x] Public-artifact check passes on the PR body and the item's tracker comments
- [x] ADR amendment check: no ADR in the diff
- [ ] Head green after review.md is committed (read after the commit)

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #110: FAIL on F1 (GO.md contradicts the depguard config), back to execute. |
| 2026-12-06 | Review attempt 2 of PR #110 (head a27ffc5): PASS. F1 fixed; N1 fixed in the PR body; N2, N3 nice-to-have. |
