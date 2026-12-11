---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#134
created: 2026-12-11
---

# Work item 134: review against the ticket (attempt 3, fresh context)

**Spec source:** issue #134 (body and comments 7607449342, the spec, and 7607532375, execute blocked by #136). **Diff:** PR #135, `git diff origin/main...HEAD`. The base is `main` @ `65a44ff`. The head is `c69925a`: the fix is `75059f3`, and `c69925a` is attempt 1's `review.md`. **PR body:** as live on 2026-12-10, after the edit that followed attempt 2.
**Reviewer:** fresh-context Claude reviewer, read-only (`gh`, `git`, `curl` GETs). Earlier attempts were not trusted, and every claim below was re-checked. **Attempt:** 3

**Verdict:** PASS

The diff has not changed since attempt 2: `git diff 75059f3 HEAD -- scripts/` is empty. The code meets the ticket. Attempt 2's F1 is fixed: the stale "govulncheck red / merges after #136" bullet is gone, and the replacement is true. Attempt 2's F2 is fixed too: every head-side link is pinned to `75059f306cfce14a917836ff1e7bc47406bdb574` and points at the line its text names. All 21 required checks pass on `c69925a`. No critical or important finding is open. Three nice-to-haves remain.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Problem, change and done-when present | Yes. The issue body has the problem (with linked lines), the decision table, the change and "Done when". Comment 7607449342 has the spec: the change, the sweep, the decisions and done-when. |
| Decisions cited, none needs human approval | Yes. All 3 rows in the issue are `cited` (Alexis, 2026-12-10, run prompt; option (a) on #76). |
| Definition of done | The pre-merge part is the three checks requiring 201, no 200-only first creation in `scripts/`, and CI green. The test-env part is #76's live verify. Documents: none are named, and ADR-006 already says 201. |

**Grade:** usable as is.

## Diff stat

`docs/work/134/review.md | 117 +` (attempt 1) and `scripts/chat-flow.sh | 9 ++--`. Nothing changes in `internal/`, `cmd/` or `docs/adr/`.

## Claims checked against the diff

| Claim | Evidence | Result |
|---|---|---|
| On `ffdb080`, L224, L231 and L254 require 200 | `git show ffdb080:scripts/chat-flow.sh` L224, L231, L254: `== "200"` | holds |
| At the head they require exactly 201, and each failure message names the expected status | head L227, L234, L257: `== "201"`, `..., expected 201: ...` | holds |
| The server answers 201 to a first CreateChat/AddMember and keeps 200 on a replay | `ffdb080:internal/chatmgmt/port/idempotency.go` L115-L128 (L125-L127 is the replay early return). ADR-006 L916 and L1224 (`201 Created`), L2021 (§10.3: a replay answers 200), L2118-L2120 (§10.5: the sentinel answers 200) | holds |
| The replay status cannot occur at steps 8, 8a and 8d | `req()` sends no `Idempotency-Key`. Step 8 creates a group, so the direct-chat sentinel does not apply. 8a adds C, who is not yet a member. 8d adds a fresh UUID | holds |
| One-pass sweep: no 200-only check on a first creation is left in `scripts/` | `grep -n '"200"\|20[01]' scripts/*.sh` at the head. The 200-only checks after a creating POST are replays: chat-flow L142; m1.4-flow L126, L162 (race tally, 200 plus replay header), L184. The first creations accept 201: chat-flow L126, L227, L234, L257; m1.4-flow L118, L181, L201; listchats-flow L73, L78, L81. Every other `"200"` follows an auth, list, PATCH, mute, leave or DELETE call | holds |
| `bash -n` and `shellcheck` exit 0 | Re-run by this reviewer: `bash -n scripts/chat-flow.sh` exits 0, and `koalaman/shellcheck:stable` exits 0 | holds |

## Definition of done (pre-merge)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | The three checks require 201, and no 200-only first creation is left | the claims table above | yes |
| 2 | Required checks green on the head (the merge commit is checked at verify) | see *Required checks* below | yes on the head |
| D | Documents: none | ADR-006 L916, L1224, L2021 and L2118 match the code | yes |

DoD 3, the live pass, is #76's verify in the test environment. It is out of scope here.

## Required checks (`gh pr checks 135 --required`, head `c69925a`)

All 21 pass: Architecture, Build, Docker Build (chatmgmt, fanout, gateway, ingest), Go Lint, Proto Lint & Breaking, Substrate Boundary, Terraform Validate, Unit Tests, adr-amendment, assignee-check, branch-name-check, claims-check, gitleaks, **govulncheck**, pr-body-check, pr-title-check, script-test, shared-scripts. `pr-body-check` and `pr-title-check` ran again after the PR-body edit, and both passed on the re-read. `mergeStateStatus` is `BLOCKED`, which fits a required review that has not been given yet. No check is failing.

## Attempt 2 findings: verified

| Attempt 2 | Status | Evidence |
|---|---|---|
| F1 (important): stale "govulncheck red / merges after #136" bullet | **fixed** | The *How Tested* bullet now reads: "Required checks: all green after the rebase onto `main` `65a44ff` ... `govulncheck` failed on the first head (`ba7edf5`) ... fixed on `main` by #137 (#136)". This is true: all 21 checks pass, #136 closed 2026-12-11T03:11Z, and `65a44ff` is #137 |
| F2 (nice-to-have): head links pinned to `ba7edf5` | **fixed** | `grep -c ba7edf5196` on the body returns 0. 10 distinct blob links use `75059f306cfce14a917836ff1e7bc47406bdb574`. `75059f3` is an ancestor of the PR head, so `refs/pull/135/head` keeps it reachable after the branch is deleted. Each one was read at `75059f3`: chat-flow L126 (200 or 201 create-chat), L142 (replay 200), L218-L220 (the new comment), L227-L257 (the three `== "201"` lines at L227, L234 and L257); m1.4-flow L126 (replay 200), L162 (race tally of replays), L181 and L201 (201 or 200), L184 (replay plus header); listchats-flow L73 (`^20[01]$`). Each points at the line its text names |
| F3 (nice-to-have): two H1s in the committed attempt-1 `review.md` | still open | N1 below |

## Lenses and gate checks

| Lens / check | Result |
|---|---|
| L1 generic equality on crypto key types | no hit (shell only) |
| L2 every PR claim links its source or says "no link: reason" | no hit. The live failure, the decision, ADR rows, the server code and the checks are linked. The sweep, `bash -n` and `shellcheck` give "no link: a local run, reproducible ..." |
| Public artifacts (`public-artifact-check.sh`, using the deny file named by `factory-config.sh env`, 17 patterns) | clean on 5 inputs: the PR body, the #134 body, comments 7607449342 and 7607532375, and the committed `docs/work/134/review.md` |
| ADR amendments (`adr-amendment-check.sh origin/main HEAD`) | "no ADR changed", exit 0 |
| Links (26 distinct in the PR body) | 25 return 200. The attribution link `claude.com/claude-code` returns 302 (template boilerplate). The `ffdb080` links are also correct: chat-flow L224, L231 and L254, idempotency.go L115-L128 and L125-L127, ADR-006 L916, L1224, L2021 and L2118. #76 comment 7606780939 says "create-group answered **201**; L224 requires 200", which matches the body |

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Fix |
|---|---|---|---|---|
| N1 | nice-to-have | The committed attempt-1 `docs/work/134/review.md` has two H1 titles in a row, and its verdict (FAIL) is now out of date. | `c69925a:docs/work/134/review.md` L8-L10 | When this review is committed, keep attempt 1 as `review-1.md` (as #136 does) and commit this file as `review.md`. Otherwise, delete the second H1. |
| N2 | nice-to-have | Two parts of the #134 tracker are stale. The issue body's status block says "Stage: context · PR: none yet · Next: spec". Comment 7607532375 says "Execute: blocked by #136", which is no longer true. | `gh issue view 134` | Update the status block to review / PR #135, and post a short comment saying #136 is closed and the branch was rebased onto `65a44ff`, with all checks green. |
| N3 | nice-to-have | The checks bullet's wording "all green after the rebase onto `main` `65a44ff`, first on `c69925a`" is unclear: "first" reads as "earlier". | PR body *How Tested*, line 5 of that list | Reword: "all green on `c69925a`, the first head after the rebase onto `main` `65a44ff`". |

All instances are listed. No other stale claim was found in the PR body. "Not yet run" for the live pass, the DoD bullets and the measurement bullet are still true.

## Raise the bar (not blocking)

- `scripts/chat-flow.sh` L146-L149, older than this PR, says `X-Idempotent-Replay` "is set nowhere". The sentinel replay sets it (idempotency.go L115-L127, ADR-006 §10.5). Step 3 could assert the header, and the stale comment could go.
- Steps 8, 8a and 8d could also assert that `X-Idempotent-Replay` is absent, as `m1.4-flow.sh` L119 does.
- A follow-up could tighten the "200 or 201" first-creation checks (chat-flow L126; m1.4-flow L181, L201; listchats-flow L73, L78, L81). The ticket leaves them out on purpose.
- Run `shellcheck` on `scripts/*.sh` in CI, and add a `script-test` case that flags a 200-only check right after a creating `POST /chats` or `/members` call.

## Gate

- [ ] `review.md` committed on the PR head (this file: not yet, because this reviewer is read-only)
- [x] No open critical or important findings
- [x] Every document in the definition of done is updated and matches the code (none named; ADR-006 matches)
- [x] Public-artifact check passes on the PR body and the tracker comments
- [x] ADR amendment check passes
- [x] Head green: 21/21 required checks pass on `c69925a` (re-read after `review.md` is committed)

## Changelog

| Date | Change |
|---|---|
| 2026-12-10 | Review attempt 3 of PR #135 against #134, fresh context, after the PR-body edit that followed attempt 2. |
