# Work item 34: review against the ticket

**Spec source:** issue #34 (ticket template v0.1). **Diff:** PR #32, squash-merged as `7ab5429`.
**Reviewer:** Claude Code, 2026-11-29, full context.

**Ran after the merge, not before.** The phase 3 brief ordered the merge once checks were green and the description, decisions and manifest were done, and it never scheduled this step. So definition-of-done item 4 was met late. Recorded as a process finding, below.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes |
| Decision section: every concern cited or answered by Alexis | Yes: 1 cited (ADR-006 §4.2), 5 answered 2026-11-29 |
| Definition of done: each item tagged and naming an artifact | Yes (7 items) |

## Claims checked against `main` @ `7ab5429`

| Ticket claim | Where it holds | Result |
|---|---|---|
| `items` of flat `ChatListItem` with `my_membership`, and `other_member` on direct chats | `proto/messaging/v1/chatmgmt.proto` (`ChatListItem`, fields 7 and 8; `items = 3`) | holds |
| `chats` kept, deprecated, still populated in the same order | `chatmgmt.proto` (`chats = 1 [deprecated = true]`); `internal/chatmgmt/port/chat_handler.go` (`Chats: chats`, annotated) | holds |
| `participant_ids` written at creation, as the sorted pair | `internal/firestore/chat_tx.go` (`SortedPair` in the creation transaction); `documents.go` | holds |
| At most three round trips: memberships, a batched chat read, a batched user read skipped with no direct chats | `internal/chatmgmt/app/chat_service.go` `ListChats` and `fillOtherNames` (returns early with no direct chats) | holds |
| Missing chat skipped and logged; bad pair gets no `other_member` and is logged | `chat_service.go` (`membership references a missing chat`; `direct chat does not name the caller and one other participant`) | holds |
| The ten named tests exist | `internal/chatmgmt/app`, `internal/chatmgmt/port`, `internal/firestore` | 10/10 present |
| Required checks green before merge | 11/11 pass on `1e6a2e8` | holds |

## Findings

| Severity | Finding | Evidence | Disposition |
|---|---|---|---|
| Nice-to-have | 19 double-encoded UTF-8 characters (mojibake: an em dash stored as `c3 a2 c2 80 c2 94`) in comments in `internal/chatmgmt/app/chat_service.go`, introduced by #32 (0 before it). Comments only; no behaviour change. | `git grep -c $'\xc3\xa2\xc2\x80' 7ab5429 -- '*.go'` gives 19 in that file; 0 at `4a4d917` | Not blocking. A one-commit fix whenever the file is next touched |
| Process | The review ran after the merge | this file | The pipeline should place review before merge |

No critical or important findings.

## Raise the bar (not blocking)

- `fillOtherNames` fails the whole list if the batched user read errors. That is consistent with treating a store error as an error. It is distinct from the per-chat drift that is skipped, and worth one sentence in `chat-list.md`.
- Direct chats created before ADR-023 v1.5 carry no `participant_ids` and would get no `other_member`. ADR-023 v1.5 records why no backfill is needed: the dev database is destroyed at every teardown.

## Changelog

| Date | Change |
|---|---|
| 2026-11-29 | Review of #32 against #34, run after the merge. |
