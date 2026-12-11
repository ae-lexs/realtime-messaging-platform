---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#134
created: 2026-12-11
---

# Work item 134: review against the ticket (attempt 2, fresh context)

**Spec source:** issue #134 (body and its two comments), vault `work/134/spec.md` and `context.md`. **Diff:** PR #135, `git diff origin/main...HEAD` with base `main` @ `65a44ff` and head `c69925a` (the fix is `75059f3` and attempt 1's `review.md` is `c69925a`). **PR body:** as live on 2026-12-10.
**Reviewer:** fresh-context Claude reviewer, 2026-12-10, read-only (`gh`, `git`, `curl` GETs). Attempt 1's findings were re-checked against the evidence and not taken on trust. **Attempt:** 2

**Verdict:** FAIL

The code is correct, and it is the same code that attempt 1 reviewed. `git diff ba7edf5 HEAD -- scripts/` is empty, so the rebase changed only what `main` brought in (#137: `go.mod`, `go.sum`, `docs/work/136/`). Attempt 1's F1 is now resolved on `main` (#136 closed 2026-12-11T03:11Z). F2 to F5 are fixed in the PR body. One important finding is left, F1 below: after the rebase, the PR body still says `govulncheck` fails and that the PR waits on #136. That claim is now false. It is a fix to the PR body only, with no new commit. Separately, the gate's green-head precondition is not met yet, because 8 required checks were still running when this review was written.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present | Yes: problem, context, proposed solution, decision, test plan, measurement plan, definition of done. Evidence records point to context E1 to E4, which is acceptable. |
| Decision rows cited, none needing human approval | Yes, all 5 rows are `cited` (run prompt of 2026-12-10, option (a) on #76, ADR-006 §4.1/§4.5). |
| Definition of done tagged, artifacts named, Documents row | Yes. Rows 1 and 2 are pre-merge and row 3 is test env. Row D is "none" and gives a reason (ADR-006 already says 201; context §6). |

**Grade:** usable as is.

## Diff stat

`git diff --stat origin/main...HEAD`: `docs/work/134/review.md | 117 +`, `scripts/chat-flow.sh | 9 ++--`. Both files are inside context Pn. Nothing is touched in `internal/`, `cmd/` or `docs/adr/`.

## Claims checked against the diff

| Claim | Where it holds | Result |
|---|---|---|
| On `ffdb080`, L224, L231 and L254 require 200 (P1) | `ffdb080:scripts/chat-flow.sh`, plus #76's comment 7606780939 ("create-group answered **201**; L224 requires 200") | holds |
| At the head they require exactly 201 and name the status in the failure message | head `scripts/chat-flow.sh` L227, L234, L257: `== "201"`, `..., expected 201: ...` | holds |
| The server answers 201 to a first CreateChat/AddMember, and keeps 200 on a replay | `ffdb080:internal/chatmgmt/port/idempotency.go` L115-L130 `createdOnFirstCreation`. ADR-006 L916 and L1224 (`201 Created`), L2021 (§10.3: a replay answers 200 with `X-Idempotent-Replay`), L2118-L2120 (§10.5: the direct-chat sentinel also answers 200) | holds |
| The replay status cannot occur at 8, 8a and 8d | `req()` sends no `Idempotency-Key`. Step 8 creates a group, so the sentinel (direct only, §10.5) does not apply. 8a adds C, who is not yet a member. 8d adds a fresh UUID | holds |
| One-pass sweep: no 200-only check on a first creation remains in `scripts/` | `grep -n '"200"' scripts/*.sh` at the head. Every 200-only check that follows a creating POST is a replay: chat-flow L142; m1.4-flow L126, L162, L184. Every other first creation accepts 201: chat-flow L126; m1.4-flow L118, L181, L201; listchats-flow L73, L78, L81. `chat.sh` and `telemetry-proof.sh` send no chat REST call. The other POSTs are auth, mute/unmute/leave, Firestore and Grafana calls | holds |
| `bash -n` and `shellcheck` exit 0 | Re-run by this reviewer at the head: `bash -n` exit 0; `docker run koalaman/shellcheck:stable /s/chat-flow.sh` exit 0 | holds |

## Definition of done (pre-merge)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Three checks require 201; no 200-only first creation left | claims table | yes |
| 2 | Required checks green on the head and on the merge commit | See *Required checks* below. 13 pass and 8 were pending; none has failed | **not yet** (still running) |
| D | Documents: none | ADR-006 L916, L1224, L2021 and L2118 match the code | yes |

DoD 3, the live pass, is #76's verify in the test environment. It is not checked here.

## Required checks on the head (`gh pr checks 135 --required`, `c69925a`)

- **pass (13):** adr-amendment, Architecture, assignee-check, branch-name-check, Build, claims-check, gitleaks, pr-body-check, pr-title-check, Proto Lint & Breaking, shared-scripts, Substrate Boundary, Terraform Validate.
- **pending (8, still running when this review was written):** Docker Build (chatmgmt, fanout, gateway, ingest), Go Lint, **govulncheck**, script-test, Unit Tests.
- **fail:** none. `mergeStateStatus` is `BLOCKED` while the checks run.

`govulncheck` is expected to pass now that `main` has `golang.org/x/net` v0.64.0 (#137), but it had not reported yet. Re-read the checks before merging.

## Attempt 1 findings: verified

| Attempt 1 | Status now | Evidence |
|---|---|---|
| F1 govulncheck red (x/net) | resolved on `main` by #137 (#136 closed). On this head the check is pending, not yet green | the required-checks list above |
| F2 sweep result incomplete | **fixed**. The *How Tested* green bullet lists chat-flow L142 and m1.4-flow L126, L162, L184 as the 200-only replays, which matches the grep above | PR body |
| F3 L142 cited §10.3 instead of §10.5 | **fixed**. It now links ADR-006 §10.5 at L2118 (the heading of §10.5; the sentence is at L2120) | `ffdb080` ADR-006 L2118-L2120 |
| F4 quoted output not in the linked comment | **fixed**. It now says "create-group answered 201 where L224 requires 200", which matches comment 7606780939 | #76 comment |
| F5 rollback criterion backwards | **fixed**. It now reads: "the gate stays red and a server bug is opened" | PR body *Rollout and verification* |
| F6 attribution link 302 | kept as template boilerplate (still 302 → 200) | `curl` |

## Lenses and gate checks

| Lens / check | Result |
|---|---|
| L1 generic equality on crypto key types | no hit (shell only) |
| L2 every PR claim links its source or says "no link: reason" | **hit**: F1 below. Every other claim links its source or gives a "no link" reason |
| Public artifacts (`public-artifact-check.sh`, deny file from `factory-config.sh env`, 17 patterns) | clean on the PR body, the issue #134 body, comments 7607449342 and 7607532375, and the committed `docs/work/134/review.md` |
| ADR amendments (`adr-amendment-check.sh origin/main HEAD`) | "no ADR changed", exit 0 |
| Links (26 in the PR body) | 25 return 200 and the attribution link returns 302. Every `ba7edf5` line link was re-read at `ba7edf5` and points at the line the text names (chat-flow L126, L142, L218-L220, L227-L257; m1.4-flow L126, L162, L181, L184, L201; listchats-flow L73). Every `ffdb080` link is correct as well (chat-flow L224/L231/L254, idempotency.go L115-L128 and L125-L127, ADR-006 L916/L1224/L2021/L2118). Those script lines are identical at the new fix commit `75059f3` |

## Findings

| # | Severity | Finding | Evidence | Exact fix |
|---|---|---|---|---|
| F1 | important (L2, stale claim) | The PR body's *How Tested* bullet still says: "Required checks on this head: all green but `govulncheck`, which fails on two advisories in `golang.org/x/net` v0.62.0 ... This PR merges only after #136 lands and the branch is updated". That is no longer true. #136 closed on 2026-12-11T03:11Z, #137 is on `main` (`65a44ff`), and the branch was rebased onto it. On `c69925a`, `govulncheck` is pending, not failing. A reader of the body would think the PR is still blocked. | `gh issue view 136`: CLOSED; `git log origin/main..HEAD` sits on `65a44ff`; the required-checks list above | Edit the PR body only, with no new commit (stages/review.md, *On fail*). Once the checks finish, replace the bullet with: "Required checks on this head (`c69925a`): all green ([checks](https://github.com/ae-lexs/realtime-messaging-platform/pull/135/checks)). `govulncheck` failed on the first head (`ba7edf5`) on two advisories in `golang.org/x/net` v0.62.0, not on this diff. Fixed on `main` by #137 ([#136](https://github.com/ae-lexs/realtime-messaging-platform/issues/136)), and this branch was rebased onto it." If any check fails instead, name it in the bullet. |
| F2 | nice-to-have | The PR body's head-side links are pinned to `ba7edf5`, the head before the rebase, which is no longer on the PR branch. The links resolve today (200) and point at the right lines, but nothing on the branch keeps that commit reachable after the merge deletes the branch. The links are: chat-flow L126, L142, L218-L220, L227-L257; m1.4-flow L126, L162, L181, L184, L201; listchats-flow L73. | `git diff ba7edf5 75059f3 -- scripts/` is empty, so the line numbers carry over unchanged | In the same PR-body edit, replace `ba7edf5196bafe90a06a8e2aabba3e65d7927bca` with `75059f3`'s full SHA in all 11 links. The line numbers do not change. |
| F3 | nice-to-have | The committed `docs/work/134/review.md` (attempt 1) has two H1 titles in a row: "...(attempt 1, fresh context)" and then "...against the ticket". | `c69925a:docs/work/134/review.md` L8-L10 | When this attempt-2 review is committed, delete the second H1 (`# Work item 134: review against the ticket`) from the attempt-1 file, or keep attempt 1 as `review-1.md` (the pattern #136 uses) and commit this file as `review.md`. |

All instances are listed. F2 names every link pinned to `ba7edf5`. No other stale claim was found in the PR body: the "Not yet run" live pass and the DoD and measurement bullets are still true.

## Raise the bar (not blocking)

- `scripts/chat-flow.sh` L146-L149, older than this PR, says `X-Idempotent-Replay` "is set nowhere". Since M1.4, a sentinel replay sets it (`idempotency.go` L115-L127, ADR-006 §10.5). Step 3 could assert the header and drop the stale comment.
- Steps 8, 8a and 8d could also assert that `X-Idempotent-Replay` is absent, as `m1.4-flow.sh` L119 does.
- A follow-up could tighten the "200 or 201" first-creation checks (chat-flow L126; m1.4-flow L181, L201; listchats-flow L73, L78, L81). The spec leaves them out on purpose (Decision row 5).
- Run `shellcheck` on the flow scripts in CI, and add a `script-test` case that flags a 200-only check right after a creating `POST /chats` or `/members` call.

## Gate

- [ ] `review.md` committed on the PR head (this file: not yet)
- [ ] No open critical or important findings (F1 open; it is a PR-body fix)
- [x] Every document in the definition of done updated and matching the code (none named; ADR-006 matches)
- [x] Public-artifact check passes on the PR body and the tracker comments
- [x] ADR amendment check passes
- [ ] Head green: 8 required checks pending on `c69925a` (none failed)

## Changelog

| Date | Change |
|---|---|
| 2026-12-10 | Review attempt 2 of PR #135 (rebased onto `65a44ff`) against #134, fresh context. |
