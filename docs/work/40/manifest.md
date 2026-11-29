---
id: 40
title: "M1.4: Idempotency-Key (ADR-006)"
stage: review           # gate passed; waiting for Alexis to merge, then verify (D4 session)
issue: https://github.com/ae-lexs/realtime-messaging-platform/issues/40
pr: https://github.com/ae-lexs/realtime-messaging-platform/pull/41
branch: docs/work-40-m1.4
repo: ae-lexs/realtime-messaging-platform
artifacts:
  - https://github.com/ae-lexs/realtime-messaging-platform/issues/40
  - docs/work/40/context.md
  - https://github.com/ae-lexs/realtime-messaging-platform/pull/41
  - docs/work/40/red-1.log
  - docs/work/40/red-2.log
  - docs/work/40/review.md
stages:
  - name: context
    entered: 2026-11-29T03:45:50Z
    left: 2026-11-29T03:47:00Z
    gate_evidence: https://github.com/ae-lexs/realtime-messaging-platform/blob/e6d4219/docs/work/40/context.md
  - name: spec
    entered: 2026-11-29T03:47:00Z
    left: 2026-11-29T03:56:43Z
    gate_evidence: https://github.com/ae-lexs/realtime-messaging-platform/issues/40  # Decision section: D1-D4 answered by Alexis; 422-vs-409 cited to ADR-006
  - name: execute
    entered: 2026-11-29T03:56:43Z
    left: 2026-11-29T04:19:00Z
    gate_evidence: https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/46224081213  # CI on b0fdf06: 11/11 required checks green, incl. gitleaks
  - name: review
    entered: 2026-11-29T04:19:00Z
    left: 2026-11-29T04:25:02Z          # gate FAILED: back to execute (F1)
    gate_evidence: null  # no pass; the failing review is in the log below
  - name: execute
    entered: 2026-11-29T04:25:02Z
    left: 2026-11-29T04:28:21Z
    gate_evidence: https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/46224708033  # CI on dc9ec60: 11/11 green
  - name: review
    entered: 2026-11-29T04:28:21Z
    left: 2026-11-29T04:35:20Z
    gate_evidence: https://github.com/ae-lexs/realtime-messaging-platform/blob/0494292/docs/work/40/review.md  # attempt 2 passes; CI run 46225288853 on 0494292: 11/11 green
updated: 2026-11-29T05:28:27Z
external_updated: 2026-11-29T03:56:43Z
---

# Work item 40: M1.4, Idempotency-Key (ADR-006)

<!--
Manifest template v0.2 (ae-lexs/ai-software-factory, templates/manifest.md).
A stage's `left` is set only together with `gate_evidence`. The issue is the
source of truth: sync from it before acting; write to it first, then here.
-->

The spec is the issue body. The context is `context.md`. No code at this stage.

## Log

| When (UTC) | Stage | Change |
|---|---|---|
| 2026-11-29T03:45:50Z | context | Issue #40 created at `stage:context`. Reading of ADR-006 §10, the plan and the code started about 2 min earlier, before the issue existed, so the recorded interval understates context work by about 2 min. |
| 2026-11-29T03:47:00Z | context → spec | Gate: `context.md` committed (`e6d4219`) with 8 evidence records, 5 predictions and listed unknowns; every claim cited; committed evidence only, no deploy. |
| 2026-11-29T03:47:53Z | spec | Spec written into #40. Labels `stage:spec` and `needs-human-approval`. Four decisions (D1–D4) wait for Alexis. The gate stays shut. |
| 2026-11-29T03:56:43Z | spec → execute | Gate: Alexis answered D1–D4 (recorded in #40). The IETF 422-versus-409 question is decided by ADR-006 §10.2 (409 for a different body) and §10.4 (concurrent same key: one commits, the rest replay), so it is cited. `needs-human-approval` removed; `stage:execute`. |
| 2026-11-29T04:00:00Z | execute | **Red 1** (`2989610`, `red-1.log`): 4 FAIL by assertion and 1 control PASS in `internal/chatmgmt/port`. P1: `Idempotency-Key` not forwarded. P3: first create/add answer 200, not 201; the replay metadata surfaces as `Grpc-Metadata-X-Idempotent-Replay`; a gone-resource replay has no header. Control: GetChat stays 200. |
| 2026-11-29T04:03:30Z | execute | **Red 2** (`55b0eb3`, `red-2.log`): `domain`, `firestore`, `chatmgmt/app` and `chatmgmt/port` fail to build (`undefined: ValidateIdempotencyKey, IdempotencyKeyDocID, DecideIdempotencyKey, app.IdempotencyKey, requestHash, idempotencyKeyFrom …`). The live gate (`-tags=integration`) also fails to build, and cannot run here (D4). The first attempt was blocked by the gitleaks hook on 3 UUID test constants named `*key*`; they were renamed and no allowlist entry added. No implementation commit precedes this row. |
| 2026-11-29T04:12:00Z | execute | **Green**: `55771b0` (behaviour), `e632b2c` (Terraform TTL), then `5efbedb` (refactor, structure only) and `b0fdf06` (docs). **One recorded re-run:** `internal/auth` `TestRemoteKeyStoreRefreshPicksUpARotation` failed once under the full `go test -race` run. This branch does not touch `internal/auth`, and the test passed 3 of 3 in isolation; classified as a timing flake, with no code change. `TestServeMuxOptionsIncludesTheHeaderMatcher` was updated from 2 to 4 options, because the option set grew by spec; each new option has its own behaviour test. Lint fixes (complexity, exhaustive switch) were made by extracting `beginKeyed`/`finishKeyed`, not by relaxing lint. |
| 2026-11-29T04:19:00Z | execute → review | Gate: CI run 46224081213 on `b0fdf06`, 11/11 required checks green. `make ci-local` also green. P5 holds: 33 files changed, all inside the predicted set. PR #41 marked ready. |
| 2026-11-29T04:25:02Z | review → execute | **Review attempt 1** (fresh session, given only the spec #40 and the diff): **gate fails**. 1 important (**F1**: the teardown `state rm` step promised by Proposed solution 1, DoD 6 and measurement 5 is missing) and 3 nice-to-have (AddMember replay checks write rather than read authorization; godoc of `requireCaller` displaced; no store tests for "refusal not recorded" or §10.5 case 3). Back to execute, per `stages/review.md` On fail. Fixes: `fix(scripts)` (F1), `test(errmap)`, `style(chatmgmt)`. |
| 2026-11-29T04:28:21Z | execute → review | Gate: CI run 46224708033 on `dc9ec60`, 11/11 green, after the F1 fix. Review attempt 2 starts. |
| 2026-11-29T04:35:20Z | review, gate passed | Review attempt 2 (fresh session): **gate passes**, no open critical or important findings, two nice-to-have open. `review.md` committed in `0494292`; CI run 46225288853 on that head, 11/11 green. **Stopped before merge: Alexis merges.** Verify (DoD 7–9) runs in the paid session after merge, batched with #38 (D4). |
| 2026-11-29T05:28:27Z | review (post-gate, docs only) | Alexis answered D5–D7 on #40 (2026-11-29). D5 keeps the stricter replay authorization, so **ADR-006 v1.3** amends §10.4 to match the code (security change: yes; v1.2 text kept, struck through), with `chats-and-members.md` updated to match. ADR-023's v1.6 entry gains reason, evidence and security flag (the new ADR amendment standard). Docs-only `7d66c5a`; no code changed. The ADR amendment check passes on both ADRs. Review gate evidence still `0494292`; CI must be green on the new head before merge. |
