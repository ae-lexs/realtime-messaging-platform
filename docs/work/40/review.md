# Work item 40: review of PR #41 against the ticket

**Spec source:** issue #40 (ticket template v0.1, D1–D4 answered by Alexis). **Diff:** `git diff main...` at `ab7d69b`; the last code commit is `dc9ec60`.
**Reviewer:** a fresh Claude Code session given only the spec, the diff and ADR-006 §10 (the factory's `stages/review.md`). Two attempts.

| Attempt | Head | Verdict |
|---|---|---|
| 1 | `5efc558` | **Gate fails.** Important finding F1: the teardown `state rm` step the spec promised (Proposed solution 1, DoD 6, measurement 5) was missing. Back to execute |
| 2 | `ab7d69b` | **Gate passes.** No open critical or important findings |

## Step zero: grade the spec

Every section is present. All 10 definition-of-done items are tagged and name an artifact. One drift: DoD 2 names `rest_options_test.go` for P3, but the P3 red tests are in `internal/chatmgmt/port/replay_status_test.go`.

## Definition of done, pre-merge items

| # | Item | Status | Evidence |
|---|---|---|---|
| 1 | D1–D4 answered | met | #40 Decision section; manifest row 03:56:43Z |
| 2 | Red then green for P1 and P3 | met | red `2989610` (`header_matcher_test.go`, `replay_status_test.go`, `red-1.log`: 4 fail by assertion, 1 control passes), then green in `55771b0` |
| 3 | Unit tests pass; required checks green on the head | met | `go test ./internal/...` all ok; CI run 46224708033, 11/11 on `dc9ec60`. The head after this file is confirmed in the manifest |
| 4 | `review.md` with no open critical or important findings | met | this file |
| 5 | ADR-023 v1.6, plan M1.4 status, `chats-and-members.md` | met | collection row and v1.6 changelog; plan v2.10 "code in review, gate pending"; rules, data, operations and the replay-header contract (D2) and "ignored elsewhere" (D3) |
| 6 | TTL field in Terraform; teardown handles it | met (after F1) | `google_firestore_field.rest_idempotency_keys_ttl`; `scripts/teardown.sh` drops the three TTL fields from state before destroy, skipping any not in state (`f4e440c`) |

## Red-first proof

`2989610` (P1, P3: assertion failures) and `55b0eb3` (new-API tests and the live gate: build failures) both precede the first implementation commit, `55771b0`. The manifest recorded both runs (`377e11d`) before it. Tests edited after red: `UserID` added to a test helper, a gofmt realignment, and the option count (judgement 1). None is weakened.

## Checked and correct

- **The §10.4 transaction table:** `DecideIdempotencyKey`, including expiry at `expires_at ≤ now`.
- **Reads before writes** in all three transactions, with per-attempt result reset.
- **Direct chats:** the key is read before the sentinel, and the key is recorded when the sentinel is present (§10.5 case 3).
- **A refused key `tx.Create`** reruns the transaction once, so it replays.
- **A replay of a gone resource** gives 404 with `X-Idempotent-Replay`.
- **Request-hash scope** excludes unknown fields and leaves the input untouched.
- **Key validation** accepts only a canonical UUIDv4.
- **Status codes:** 201 for a first creation, 200 plus the header for a replay.
- **A reused key** gives 409 (gRPC `AlreadyExists`, D1).
- **Other endpoints** ignore the key (D3).
- **A group replay** is re-authorized under current membership.
- **The teardown loop** is safe under `set -euo pipefail`: the probe sits in an `if`, and a failed `state rm` aborts.

## Explicit judgements

1. **`TestServeMuxOptionsIncludesTheHeaderMatcher`, 2 → 4 options: a legitimate, spec-driven update, not a weakened check.** The test still pins the exact set. Each new option has its own behaviour test through a real mux built from `ServeMuxOptions()`:
   - `WithOutgoingHeaderMatcher`: `TestReplayAnswers200WithHeader` and `TestReplayOfAGoneResourceIs404WithHeader`;
   - `WithForwardResponseOption(createdOnFirstCreation)`: `TestFirstCreationAnswers201`, with `TestOtherReadsKeep200` as the leak control.

   All of them were red in `red-1.log`, except the control.
2. **gitleaks: unchanged, no allowlist entry.** `git diff origin/main...HEAD --stat -- .gitleaks.toml .github .githooks` is empty. Three UUID test constants were named without `key`, already in red commit `55b0eb3`.
3. **The 422-versus-409 row is supported by ADR-006.**
   - §10.2: "**Same endpoint + different request body**: Returns 409 `CONFLICT` with error `IDEMPOTENCY_KEY_REUSED`".
   - §10.4: "Two requests carrying the same key can both read "absent." Firestore lets only one transaction commit. The other is either aborted and retried by the client library, in which case its re-read finds the key and it replays, or its `tx.Create` is refused with `AlreadyExists`, which is handled by re-reading the key and replaying. Either way exactly one operation commits."

   So a concurrent same-key request replays: there is no in-flight state for a 409. No `needs-human-approval` finding.

## Prediction P5

36 files changed. One is outside the predicted set: **`scripts/teardown.sh`**, which the spec itself requires (Proposed solution 1, DoD 6) and which was added to fix F1. Nothing touches ingest, gateway, fanout or Postgres. `chatmgmt.proto` is unchanged, consistent with D2. **P5 did not hold exactly: the prediction missed the teardown script the spec named.**

## Findings

| Severity | Finding | Evidence | Disposition |
|---|---|---|---|
| ~~Important~~ | **F1** (attempt 1): teardown `state rm` missing | `scripts/teardown.sh` unchanged at `5efc558` | **Fixed** in `f4e440c` |
| Nice-to-have | An `AddMember` replay runs after the role (write) check. ADR-006 §10.4 says a replay reconstructs under current *read* authorization, so a since-demoted admin gets 403 `FORBIDDEN` instead of the replay | `chat_service.go` `AddMember`: role check before `s.writer.AddMember` | Open. Read the key before the role check, or document the stricter behaviour |
| Nice-to-have | `KeyCreateRefusals` also counts the direct-chat sentinel's `AlreadyExists`, so the attribution is exact for groups only | `idempotency.go` `runKeyed`; `chat_tx.go` sentinel create | Open. Gate 1 targets groups, so measurement 2 is unaffected |
| Nice-to-have | DoD 2 names the wrong P3 test file | spec DoD 2 versus `2989610` | Noted here |
| ~~Nice-to-have~~ | `requireCaller` lost its doc comment (attempt 1) | `chat_handler.go` | **Fixed** in `69cd9d5` |

## Raise the bar (not blocking)

- **Gate 1 repetitions:** it runs once per invocation. Use `-count=15` in the paid session so the evidence matches measurement 1's "15 reps".
- **Missing store tests:** none yet for §10.5 case 3 or for "a refusal leaves no key". Add them to the live gate.
- **Key spelling:** a UUID's upper- and lower-case spellings are different keys. Lowercase before hashing.
- **Error mapping:** `errmap` rows for `IDEMPOTENCY_KEY_REUSED` were added after attempt 1 (`e5d4d2b`).

## Noted, not raised

- **REST error bodies** carry grpc-gateway's `{code, message}`, not `IDEMPOTENCY_KEY_REUSED`. This is pre-existing and is plan open item 6 (REST JSON conventions).
- **The 403 for a group replay** after lost access carries no replay header. §10.4 specifies only the 403.
- **Two speculative edge cases**, unconfirmed: a double race on `CreateDirect`, and teardown failing between `state rm` and destroy.

## Verdict

**Gate passes** at attempt 2. Alexis merges. M1.4 stays not Done until DoD 7–9 run in the paid session after merge, batched with #38 (D4).

## Changelog

| Date | Change |
|---|---|
| 2026-11-29 | Review of PR #41 against #40, attempts 1 and 2. |
