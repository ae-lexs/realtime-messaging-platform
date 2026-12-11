---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#70
created: 2026-12-11
---

# PR #133 (#70 evidence): review re-check after rebase (fresh context)

**Spec source:** issue #70 (spec as given: `spec.md`, measurement plan rows 1 and 2, definition of done item 4). **Diff:** PR #133, `origin/main...HEAD` = `65a44ff...5e84a9c` (two commits: `193aad9` evidence, `5e84a9c` review-2.md).
**Reviewer:** fresh-context subagent, 2026-12-10 (UTC 2026-12-11), read-only: `gh` reads, `curl` GETs, `git` reads in the PR worktree. **Attempt:** re-check of review attempt 1 (`docs/work/70/review-2.md`) after the rebase onto `main` `65a44ff`.

**Verdict:** PASS

No critical or important findings. The rebase changed nothing in the PR's files, the previous PASS still holds, and the PR body passes the public-artifact check and lens L2. **The merge gate is not met yet:** all 21 required checks on head `5e84a9c` were still running when this was written (4 pass, 17 pending; see Gate). The govulncheck failure that blocked attempt 1 is fixed on `main` by #137 (`golang.org/x/net` v0.64.0, #136 closed), and the PR body never mentioned it, so nothing there is stale. Only the committed `review-2.md` still describes the head as red (N5).

## Rebase: did it change the PR's own files?

| Check | Result |
|---|---|
| `git diff ffdb080 987bd6d` (pre-rebase, base `ffdb080`) vs `git diff origin/main...HEAD` (post-rebase, base `65a44ff`) | byte-identical |
| `git range-diff ffdb080..987bd6d origin/main..HEAD` | `9aadada = 193aad9`, `987bd6d = 5e84a9c` (both patches identical) |
| Files in the diff | `docs/artifacts/evidence/errmap-context-repro.log` (+31), `docs/artifacts/evidence/errmap-context-load.log` (+64), `docs/work/70/review-2.md` (+114). None is touched by `main` between `ffdb080` and `65a44ff` (that range changes `go.mod`, `go.sum` and two other files) |
| Local branch vs remote | `HEAD` = `origin/docs/70-live-evidence-for-errmap-context-codes` = `5e84a9c`; merge base = `65a44ff` (up to date with `main`); `mergeable: MERGEABLE` |

## Step zero: grade the spec

Unchanged from attempt 1: every section present, decisions cited (D1 a, D2 a, F5 to issue comments), and DoD item 4 ("Measurements 1 and 2 on the next deploy", test env, "an evidence log under `docs/artifacts/evidence/`") is the item this PR serves. **Grade:** usable as is.

## Claims re-checked (spot checks, fresh)

| Claim | Where it holds | Result |
|---|---|---|
| Measurement 1 uses the spec's exact query | `spec.md` measurement plan row 1 contains the repro log's query character for character | holds |
| Baseline `INTERNAL` +2 for 31 calls; Window 1 "2, then 13 more" | `internal-repro.log` @ `ffdb080` L20 (`OK +29, INTERNAL +2, DEADLINE_EXCEEDED 0`) and L28 (`2 in load 1, 13 more in load 2`) | holds |
| Server `OK` +30, `CANCELLED` +1, `INTERNAL` +0 | repro log: before = no series; after = `CANCELLED` 1, `OK` 30 | holds |
| 1,439 operations | load log: 240+239+240+240+240+240 = 1,439 | holds |
| Tile's gRPC expression is the dashboard's | load log ratio query = `golden-signals.json.tftpl` L57 with `job=chatmgmt`, `rate_window=15m`; result 0 for all three RPCs | holds |
| No `INTERNAL`, no REST 5xx/499/504 | load log status counts: gRPC OK/CANCELLED only; REST 200, 201, 400, 401, 403, 404 only | holds |
| `dashboard-check.sh` pins all four codes | `scripts/dashboard-check.sh` L53-L58: DEADLINE_EXCEEDED in, CANCELLED out, 504 in, 499 out | holds |
| `ffdb080` contains PR #72 | `git merge-base --is-ancestor d4266a8 ffdb080`: true | holds |

## Public artifacts (deny file from `scripts/factory-config.sh env`)

- `scripts/public-artifact-check.sh`: **clean** (17 patterns, exit 0) on the live PR body, `errmap-context-repro.log`, `errmap-context-load.log`, `review-2.md`, the issue #70 body, and all six #70 comments (including the verify comment `7607048414`).
- Manual grep of the two logs, `review-2.md` and the PR body for IPv4, `eyJ` JWTs, `AIza`/`ghp_` keys, `@` emails, 10+ digit runs, UUIDs, `id-NN` labels, `localhost:`, local paths and wiki-links: the only hits are the redaction headers ("project: redacted ...; tokens removed"), the PR body's redaction sentence, and `review-2.md`'s own description of that grep. No IDs, IPs, tokens, phone numbers or personal emails.
- Remaining identifiers are harmless: metric/RPC names, timestamps, commit SHAs, CI run IDs and a random Docker Compose run-container suffix.

## PR body (lens L2, staleness)

- All 7 distinct URLs return 200 (`curl -L`): the `ffdb080` commit, #70, #47, PR #72, `internal-repro.log` and `dashboard-check.sh` at `ffdb080`, claude.com/claude-code.
- Every checkable claim has a link or a `(no link: reason)` a reader can judge.
- **govulncheck:** the PR body does not mention govulncheck, #136 or a red/blocked head. Nothing is stale.
- The SHA-pinned links point at `ffdb080`, the deployed commit the evidence was measured on. That is still right after the rebase; they shouldn't move to `65a44ff`.

## Definition of done

| # | Item | Evidence | Met? |
|---|---|---|---|
| 4 | Measurements 1 and 2 on the next deploy, in an evidence log under `docs/artifacts/evidence/` | the two logs in this diff; the verify report's rows 1 and 2 match them | yes, on merge |
| D | Documents | delivered by PR #72 | n/a here |

## ADR amendments

The diff touches no ADR (`docs/` changes are evidence logs and a work note only). The `adr-amendment` check is required on the head and is pending.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no code in the diff |
| L2 A PR claim without a link to its source | no | every claim linked or `(no link: reason)` |

## Findings

No critical or important findings. Attempt 1's N1-N4 still apply as written in `review-2.md` (unchanged by the rebase) and are not repeated here. New ones:

| # | Severity | Finding | Evidence | Fix |
|---|---|---|---|---|
| N5 | nice-to-have | `review-2.md` describes a state the rebase superseded, in three places: (a) L12 `**Diff:** PR #133, ffdb080...9aadada (one commit, 9aadada...)`: the PR is now `65a44ff...5e84a9c`, two commits; (b) L17 "The merge gate is not met yet: the head is not green. govulncheck fails ... tracked in #136 (open ...)": #136 is closed and #137 fixed it on `main`; (c) L108 Gate "Head green: **no**. govulncheck fails". Each line is dated and SHA-pinned, so it's true of attempt 1. But the file will land on `main` as the review of record and say the head was red. | `docs/work/70/review-2.md` L12, L17, L108; `gh issue view 136`: CLOSED 2026-12-11T03:11:48Z; PR #137 `govulncheck` pass | Commit this re-check next to it, as `docs/work/70/review-3.md`. Or append to `review-2.md` a section "Re-check after rebase onto 65a44ff (2026-12-11)" saying the rebase was byte-identical (`9aadada = 193aad9`, `987bd6d = 5e84a9c`), that #137 fixed govulncheck, and what the head's check result is. Add a changelog row: "2026-12-11 \| Re-check after rebase onto `65a44ff`: PASS holds; govulncheck block resolved by #137." Don't rewrite attempt 1's lines. |
| N6 | nice-to-have | `review-2.md` has two consecutive H1 titles: L9 "Work item 70: review of the evidence PR #133 (fresh context)" and L11 "Work item 70: review against the ticket (evidence PR #133)". | `docs/work/70/review-2.md` L9, L11 | Delete L9 and its blank line L10, keeping the template's title on L11. Or fold the fix into the N5 commit. |
| N7 | nice-to-have | The work item's verify report (kept outside this repo) still says, in its Outcome and DoD row, "Evidence PR #133 is open for Alexis" and "(open for Alexis to merge)". They'll be stale once #133 merges. | the #70 verify report, DoD row 4 and Outcome | After the merge, update those two lines to "merged as `<sha>`". This edit is outside the PR. |

## Raise the bar (not blocking)

- Attempt 1's list still applies: promote `tmp/deadline-repro.sh` and `tmp/golden-load.sh` into `scripts/`; index the new logs in `docs/artifacts/evidence/README.md`; link the CI gitleaks run in How Tested bullet 3.
- Naming: the stage contract names `docs/work/<id>/review.md`. That file belongs to PR #72, so this PR's review is `review-2.md`. The manifest's review `gate_evidence` points at PR #72's `review.md` @ `e46e051`. If this re-check is committed, the manifest log row for the #133 merge should cite the file that clears #133's gate.

## Gate

- [ ] This re-check (or the N5 addendum) committed on the PR head, so the committed review reflects the head being merged
- [x] No open critical or important findings
- [x] Every DoD document updated and matching (row D is PR #72's; n/a)
- [x] Public-artifact check passes on the PR body, both logs, `review-2.md`, and every #70 tracker comment
- [x] ADR amendment check: no ADR in the diff. The CI `adr-amendment` check was pending at writing time
- [x] Branch up to date with `main` (merge base `65a44ff`)
- [ ] Head green: **pending**. `gh pr checks 133 --required` on `5e84a9c`, 21 required checks: **4 pass** (`assignee-check`, `claims-check`, `pr-body-check`, `shared-scripts`) and **17 pending** (`Architecture`, `Build`, `Docker Build` x4, `Go Lint`, `Proto Lint & Breaking`, `Substrate Boundary`, `Terraform Validate`, `Unit Tests`, `adr-amendment`, `branch-name-check`, `gitleaks`, `govulncheck`, `pr-title-check`, `script-test`). None failed. `govulncheck` passed on PR #137 (run 48703512845) with the same `go.mod` now on `main`, so it is expected to pass here. Not yet observed, and it must be read again before merge. Committing the review (first box) starts a new head, which must be green too.

## Changelog

| Date | Change |
|---|---|
| 2026-12-11 | Fresh-context re-check of review attempt 1 after the rebase onto `65a44ff`: diff byte-identical, PASS holds; N5-N7 added; required checks pending at writing. |

## After the re-check (orchestrating session)

- 2026-12-11: `main` moved to `e508b52` (PR #135, `scripts/chat-flow.sh` and `docs/work/134/` only) after this re-check. The branch was rebased onto it; `git diff origin/main...HEAD` before and after the rebase is byte-identical (`cmp`), so this re-check's verdict carries over. The required checks are re-read on the new head before the merge.
