---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#134
created: 2026-12-11
---

# Work item 134: review against the ticket (attempt 1, fresh context)

# Work item 134: review against the ticket

**Spec source:** `docs/work/134/spec.md` (spec template v0.1), with `docs/work/134/context.md`. **Diff:** PR #135, `main...ba7edf5196bafe90a06a8e2aabba3e65d7927bca` (base `ffdb080`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-10. Given the spec, the context packet, the diff and the PR body. It also read the repo at the PR head (`ba7edf5`) and `main` (`ffdb080`), and used `gh` read-only. **Attempt:** 1

**Verdict:** FAIL

The diff is correct: the three checks now require exactly 201, and no first creation in `scripts/` requires 200 only. The PR fails on two important findings. A required check is red on the head (F1, not caused by this diff), and the PR body's sweep result is wrong (F2, a fix to the PR body only).

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. Every section is present. The "Evidence records" table only points to context E1-E4, which is acceptable because the context packet holds them. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. All five rows are `cited` (run prompt of 2026-12-10, option (a) on #76, ADR-006 §4.1/§4.5). |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1-3 are tagged pre-merge or test env, and each names an artifact. Row D says "none" and gives a reason (ADR-006 already says 201; context §6). |

**Grade:** usable as is.

## Diff stat

`git diff --stat ffdb080...ba7edf5`: `scripts/chat-flow.sh | 9 ++++++---`, one file.

| Area | Files | Inside the predicted set? |
|---|---|---|
| scripts | `scripts/chat-flow.sh` | yes (context Pn). Nothing in `internal/`, `cmd/` or `docs/adr/`. |
| work item | `docs/work/134/` | not in the diff yet. Expected: `review.md` is committed by the review stage. |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none (by design: spec test plan "Red: #76 live gate on `ffdb080`, live (recorded)") | The live failure at step 8 on `ffdb080` ([#76 comment](https://github.com/ae-lexs/realtime-messaging-platform/issues/76#issuecomment-7606780939): "create-group answered **201**; L224 requires 200"). Also the static sweep: on `ffdb080`, `sed -n '224p;231p;254p' scripts/chat-flow.sh` shows `== "200"` at all three lines (P1 confirmed) | n/a. The spec accepts a recorded live red, and PR body *Trade-offs* gives the reason. |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| L224, L231, L254 (at `ffdb080`) require 200 (P1) | `main` `scripts/chat-flow.sh` L224/L231/L254: `code == "200"` | holds |
| They now require exactly 201 and name the status in the failure message | head `scripts/chat-flow.sh` L227, L234, L257: `== "201"` and `..., expected 201: ...` | holds |
| The server answers 201 to a first CreateChat/AddMember | `internal/chatmgmt/port/idempotency.go` L115-L131 `createdOnFirstCreation`: for `*CreateChatResponse` and `*AddMemberResponse`, `WriteHeader(201)` unless `x-idempotent-replay` metadata is set. Wired at `rest_options.go` L24 (`runtime.WithForwardResponseOption`). Test: `replay_status_test.go` `TestFirstCreationAnswers201` asserts 201 for `/v1/chats` and `/v1/chats/c1/members` | holds |
| A replay keeps 200 with `X-Idempotent-Replay` (ADR-006 §10.3) | ADR-006 L2021 (§10.3 v1.1 correction). In code, the replay metadata short-circuits the 201 (idempotency.go L125-L127). `chat_service.go` L131-L135: a key replay or a direct-chat sentinel hit sets `Replayed` (200 + header, §10.3/§10.5) | holds |
| The replay path cannot occur at steps 8/8a/8d | `chat-flow.sh` `req()` (L56-L67) sends no `Idempotency-Key`. Step 8 is a group (ADR-006 §10.5: the sentinel is direct-only). 8a adds C, not yet a member. 8d adds a fresh UUID | holds |
| Replays elsewhere correctly keep 200 | `chat-flow.sh` L142 (step 3, direct-pair sentinel replay); `m1.4-flow.sh` L126 (key replay), L184 (key replay, `200 && replay_header == true`), L162 (race loop: `200 && rh == true` counted as replay) | holds. None was changed, and each is a replay |
| Every script under `scripts/` was searched; no 200-only check after a first CreateChat/AddMember remains (P2) | `grep -rn POST scripts/` at head. Creating calls exist only in `chat-flow.sh`, `m1.4-flow.sh` and `listchats-flow.sh`. First-creation checks: `chat-flow.sh` L126 (200 or 201), L227/L234/L257 (201); `m1.4-flow.sh` L118 (201), L181 and L201 (201 or 200); `listchats-flow.sh` L73/L78/L81 (`^20[01]$`). The other POSTs (auth-flow, otp-reissue-probe, inspect, viewer-check, and mute/unmute/leave in chat-flow and listchats-flow) create no chat or member. Calls that expect 401/403 (chat-flow L207, L238, L261) are refusals, not creations. `scripts/lib/`, `scripts/tests/` and `scripts/chat.sh` send no chat REST call | holds |
| `bash -n` and `shellcheck` pass | `bash -n scripts/chat-flow.sh` exit 0. `docker run koalaman/shellcheck:stable /s/chat-flow.sh` exit 0 (re-run by this reviewer) | holds |
| Only `scripts/chat-flow.sh` changes (Pn) | `gh pr view 135 --json files`: one file | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | L224, L231, L254 require 201; no 200-only check on a first creation remains in `scripts/` | Claims table above | yes |
| 2 | Required checks green on the PR head and on the merge commit | `gh pr checks 135 --required`: every required check passes except **`govulncheck`: fail** ([job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48697081156/job/149686936035)). Cause: GO-2026-7051 and GO-2026-7052 in `golang.org/x/net` v0.62.0, from vuln DB 2026-12-10T21:46Z, tracked in #136 (F1) | **no** |
| D | Documents: none | Nothing named. ADR-006 §4.1 (L916), §4.5 (L1224) and §10.3 (L2021) already match the code | yes |

DoD 3 (live pass) is #76's verify, in the test environment, and is not checked here.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | The diff is shell only, with no key types. |
| L2 A PR claim without a link to its source | yes | PR body *How Tested*, bullet 3 (sweep result, `(no link: ...)`): the stated result is wrong (F2). *How Tested* bullet 1 quotes output the linked comment does not contain (F4). |

Other gate checks:
- **Public artifacts:** `public-artifact-check.sh pr-body.md` returned `public-artifact-check: clean (1 input(s), 17 patterns)`, exit 0.
- **ADR amendments:** the diff touches no ADR. The CI `adr-amendment` check passes ([job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48697081192/job/149686936240)).
- **Links:** all 21 GitHub links in the PR body return 200. Every line-number link matches the code at its commit: `ba7edf5` chat-flow L126, L142, L218-L220, L227-L257; m1.4-flow L126, L181, L201; listchats-flow L73. `ffdb080` chat-flow L224/L231/L254, idempotency.go L115-L128 and L125-L127, ADR-006 L916/L1224/L2021. The one exception is the attribution link `https://claude.com/claude-code`, which returns 302 and then 200 at `claude.com/product/claude-code` (F6).

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | A required check, `govulncheck`, is red on the head, so DoD 2 is not met and review's "green head" precondition does not hold. This diff did not cause it (one shell file changed). The vuln DB update of 2026-12-10T21:46Z added two called advisories in `golang.org/x/net` v0.62.0. `main`'s last govulncheck at `ffdb080` (2026-12-10T04:40Z) passed before that update. The PR body's "Required checks on this head" bullet does not say a check is red or why. | [govulncheck job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48697081156/job/149686936035): `FAIL: 2 called vulnerabilities not waived` (GO-2026-7051, GO-2026-7052, fixed in v0.64.0). Tracked in #136 (open). | No change to this diff. Land #136 on `main`, update this branch, and let the checks re-run. Edit the PR body's checks bullet to name the red check and link #136 until then. Never waive or skip the check to merge. |
| F2 | important (L2) | The PR body says the sweep on the head finds "The two 200-only checks left are replays" (chat-flow L142, m1.4-flow L126). There are more. **`m1.4-flow.sh` L184** `code == "200" && replay_header == "true"` is the first status check after the creating `POST /chats/${GROUP}/members` at L182, and it requires 200 only. **`m1.4-flow.sh` L162**, in the race loop after the creating `curl -X POST` at L149, accepts 200 only together with the replay header. Both are replays, so the conclusion holds, but the stated sweep output is wrong, and the sweep has no link (`no link: a local run`), so a reader can't check it. | head `scripts/m1.4-flow.sh` L149, L162, L182, L184 | Fix in the PR body only, no new commit (stages/review.md, *On fail*). List every 200-only replay check (chat-flow L142; m1.4-flow L126, L162, L184), or say "every 200-only check left is a replay" and give the sweep command inline so it can be reproduced. |
| F3 | nice-to-have | The PR body says chat-flow L142 is a replay "which ADR-006 §10.3 answers with 200". L142 is a direct-chat **sentinel** replay with no key, which ADR-006 §10.5 (L2118-L2120) governs. The code comment cites §10.3 and §10.5 together (`chat_service.go` L131-L135, `idempotency.go` L116-L118). | ADR-006 L2120 | Cite §10.5 for L142 in the same PR-body edit. |
| F4 | nice-to-have (L2) | *How Tested* bullet 1 quotes the red output as `create-group returned 201`, exit 1, and links #76's comment. That comment says "create-group answered **201**" and shows neither the script's message nor the exit status. | [#76 comment](https://github.com/ae-lexs/realtime-messaging-platform/issues/76#issuecomment-7606780939) | Paraphrase it, or link the source of the exact output (context E3). |
| F5 | nice-to-have | The rollback criterion is backwards. "If the live run shows a first creation answering 200, revert this PR". A revert would make the gate accept a server that breaks ADR-006 §4.1, which weakens a check to match a regression. | PR body *Rollback and verification*, bullet 4 | Rewrite it: keep the gate red and open a server bug. Revert only if ADR-006 itself is amended. |
| F6 | nice-to-have | The attribution link `https://claude.com/claude-code` returns 302, not 200 (final URL `https://claude.com/product/claude-code`, 200). | `curl -s -o /dev/null -w '%{http_code}'` returns 302 | Template boilerplate. Accept it, or point to the final URL. |

All instances are listed: F2 names every 200-only replay check the sweep missed (L162, L184). F3 and F4 are the only other PR-body citation problems found.

## Raise the bar (not blocking)

- `scripts/chat-flow.sh` L146-L149 (older than this PR) says `X-Idempotent-Replay` "is set nowhere". Since M1.4, a direct-chat sentinel replay sets it (`chat_service.go` L131-L135 `Replayed: existing` at L311; `idempotency.go` L115-L131; ADR-006 §10.5). Step 3 could assert `X-Idempotent-Replay: true`, and the stale comment could go.
- Steps 8, 8a and 8d could also assert that `X-Idempotent-Replay` is absent, as `m1.4-flow.sh` L119 does, so that a 201 really means a first creation.
- A follow-up could tighten the checks that accept "200 or 201" on a first creation (`chat-flow.sh` L126; `m1.4-flow.sh` L181, L201; `listchats-flow.sh` L73, L78, L81). The spec excludes them on purpose (Decision row 5), but they would not catch a first creation regressing to 200.
- A cheap guard against this recurring: run `shellcheck` on the flow scripts in CI (the PR body notes CI does not), and add a `script-test` case that flags a 200-only check right after a creating `POST /chats` or `/members` call.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (F1, F2 open)
- [x] Every document in the definition of done updated and matching the code (none named; ADR-006 matches)
- [ ] Head still green after this commit: `govulncheck` is red on `ba7edf5` (#136)

## Changelog

| Date | Change |
|---|---|
| 2026-12-10 | Review attempt 1 of PR #135 against #134. |


## After the review (this session)

- F2-F5 fixed in the PR description only (no new commit; execute rule 7 exception). F6 is template boilerplate, kept.
- F1 stays open: blocked by #136. The re-check (a fresh context given the spec, the diff and the PR body) runs after #136 lands and the branch is updated.
