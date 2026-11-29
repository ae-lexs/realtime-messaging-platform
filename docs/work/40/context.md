# Work item 40: context for M1.4, Idempotency-Key

**Stage:** context ([`stages/context.md`](https://github.com/ae-lexs/ai-software-factory/blob/main/stages/context.md)) · **Issue:** #40 · **Read against:** `main` @ `d14c875`, 2026-11-29

The world as it is, before any M1.4 code. Sources are this repo's ADRs, plan, code and **committed evidence only**: the stack is torn down, and this stage does not deploy.

## 1. Governing text

| Source | What it settles |
|---|---|
| ADR-006 §10.1 | Two operations take `Idempotency-Key`: `POST /chats` and `POST /chats/{id}/members`. `verify-otp` has its own keying and does not use the header |
| ADR-006 §10.2 | Format UUIDv4. Lifetime 24 h from first use. Scope per user and per endpoint. Same key + same body → replay; same key + different body → 409 `IDEMPOTENCY_KEY_REUSED`; a different endpoint is a separate operation |
| ADR-006 §10.3 (v1.1, v1.2 corrections) | A replay returns **200 OK + `X-Idempotent-Replay: true`**, not the original 201. Resource IDs are cached and the body is reconstructed from current state. Only successful outcomes are recorded, so a refused attempt (for example `CHAT_FULL`) re-executes on retry |
| ADR-006 §10.4 (v1.1, v1.2) | Storage: Firestore `rest_idempotency_keys`, document ID = hex SHA-256 of `user_id ‖ 0x00 ‖ method ‖ 0x00 ‖ key`. Fields include `request_hash` (deterministic Protobuf encoding, unknown fields excluded) and `expires_at` with a TTL policy. Key read first, in the same transaction as the operation. Absent → `tx.Create`; expired → `tx.Set`. An invalid key → 400 `VALIDATION_ERROR`; no header → unprotected, as today. Concurrent duplicates: exactly one commits, and **which mechanism refuses the loser is to be measured, not assumed**. Replay against changed state → 404 with the replay header, never a re-create or re-add |
| ADR-006 §10.5 | Direct chats: the key is read before the `direct_chats` sentinel. Key absent but sentinel present → return the pair's chat and record the key pointing at it. Group chats have no natural uniqueness, so the key is their only protection |
| `docs/EXECUTION_PLAN.md`, M1.4 | Delivers: the collection plus a TTL `google_firestore_field`; key handling inside the `CreateChat` (group and direct) and `AddMember` transactions; `idempotency-key` in the bridge's forwarded headers; a forward-response option for 201 versus 200 + replay header; ADR-023 v1.6 row. Five gate items (§5 below). Not on the critical path; teardown grows about 6 minutes |
| ADR-023 | The Firestore model (`direct_chats` v1.4, `participant_ids` v1.5). Its Postgres `idempotency_keys` table is unrelated: WebSocket sends, keyed by `client_message_id` |

## 2. Code genealogy (`main` @ `d14c875`)

| Concern | Where | Today | History |
|---|---|---|---|
| REST header forwarding | `internal/chatmgmt/port/header_matcher.go` | Forwards only `authorization`, `x-device-id`, `x-forwarded-for`; everything else goes to `runtime.DefaultHeaderMatcher` | Unchanged since `05ae733` (M1.2, #15) |
| REST mux options | `internal/chatmgmt/port/rest_options.go` | A header matcher and the JSON marshaler (`EmitUnpopulated`, `DiscardUnknown`). **No forward-response option**, so every success is HTTP 200 | Unchanged since `05ae733` (#15) |
| Group creation | `internal/firestore/chat_tx.go:252` `CreateGroup` | One transaction that `tx.Create`s a chat under a **caller-supplied new `ChatID`**. No uniqueness read | `4b9982f` (#25), `54a745c` (#29), `7ab5429` (#32) |
| Direct creation | `chat_tx.go:87` `CreateDirect` | The `direct_chats` sentinel dedupes by pair; returns `Existing` | Same commits |
| Member add | `chat_tx.go:319` `AddMember`; `app/chat_service.go:518` | A duplicate member → `ErrAlreadyMember` → HTTP 409 `ALREADY_A_MEMBER` / gRPC `AlreadyExists` | Same commits |
| Replay signal | `proto/messaging/v1/chatmgmt.proto:195` `CreateChatResponse.is_existing` | Set for a direct-chat sentinel hit. The comment says the REST mapping to 200 + replay header "does not do that mapping yet… Delivered by M1.4". **`AddMemberResponse` has no equivalent field** | — |
| Error taxonomy | `internal/domain/errors.go`, `internal/errmap/{http,grpc}.go` | **No `IDEMPOTENCY_KEY_REUSED` error.** 409s today: `ALREADY_EXISTS`, `ALREADY_A_MEMBER` | `4b9982f` (#25) |
| UUID validation | `internal/domain/ids.go` | `uuid.Parse` accepts any UUID version. Nothing checks for v4 | `199b107` (#1) |
| TTL pattern | `terraform/modules/firestore/main.tf` | `sessions_ttl`, `otp_requests_ttl` (`ttl_config {}`, single-field indexes off) | `8589f36` (#14), `05ae733` (#15) |
| Collections | `internal/firestore/collections.go` | 7 collections; no `rest_idempotency_keys` | — |

`git grep -i 'idempot|X-Idempotent-Replay|rest_idempotency'` over Go, Terraform and proto finds only comments, the direct-chat sentinel tests, and the unrelated `client_message_id` path. **No Idempotency-Key code exists.**

## 3. Evidence records

| # | Question | Exact command | Output (redacted) | Meaning |
|---|---|---|---|---|
| E1 | Does any Idempotency-Key handling exist? | `git grep -n -i -E 'idempot\|X-Idempotent-Replay\|rest_idempotency' -- '*.go' '*.tf' '*.proto' ':!gen'` | 21 lines: comments, direct-chat sentinel tests, `client_message_id` | None exists |
| E2 | Does the bridge forward `Idempotency-Key`? | read `internal/chatmgmt/port/header_matcher.go` | `forwardedHeaders` = `authorization`, `x-device-id`, `x-forwarded-for` | Not forwarded explicitly. The default matcher forwards only permanent headers and `Grpc-Metadata-*`, and the existing test asserts it drops custom headers (`TestIncomingHeaderMatcherDiffersFromTheDefault`) |
| E3 | What status does a first creation return over REST? | `grep -n 'HTTP' docs/artifacts/evidence/m1.3-flow.log` | `direct chat created (…), HTTP 200` | 200 today, where ADR-006 §4.1 specifies 201 |
| E4 | Does a replay carry `X-Idempotent-Replay`? | `sed -n 21,24p docs/artifacts/evidence/m1.3-flow.log` | `same chat returned, is_existing=true` (body field only) | The replay is signalled in the body, not the header |
| E5 | How did Firestore resolve concurrent creates on one document (the closest analogue)? | `grep -c 'refused=true' docs/artifacts/evidence/m1.3-direct-pair-{pessimistic,optimistic}.log` | 0 and 0, across 225 racer lines each (15 reps per mode, 2026-08-10) | `tx.Create` refused no racer; contention resolved every race. M1.4's gate must count both mechanisms (ADR-006 §10.4) |
| E6 | What does a third TTL field cost at teardown? | `grep -n TOTAL docs/artifacts/evidence/m1.1-teardown.log` | `TOTAL 1606 s`, with the two TTL fields `state rm`'d first (2 s) to avoid about 6 min of field deletion | Use the same `state rm` step for a third field, or teardown grows by about 6 min (plan M1.4) |
| E7 | Can a retried group create produce two groups? | read `chat_tx.go:252-300` | `tx.Create(t.chatRef(params.ChatID), chat)` with a new `ChatID` per call; no read for an existing group | Yes: each retry is a new chat |
| E8 | Is there a v4 check? | `git grep -n uuid internal/domain/ids.go` | `uuid.Parse(raw)` only | A v4 check must be added (ADR-006 §10.4: anything else → 400) |

## 4. Checkable predictions (against `main` today)

| # | Prediction | How to check |
|---|---|---|
| P1 | `IncomingHeaderMatcher("Idempotency-Key")` returns `ok == false` today | A unit test next to `header_matcher_test.go`; it fails until the header is added |
| P2 | Two `CreateChat` calls for the same group body produce **two different `chat_id`s** today, with or without the same `Idempotency-Key` | A store integration test against Firestore, or the service test with the fake store (E7) |
| P3 | A first `CreateChat` over REST answers **200**, and a sentinel replay carries **no `X-Idempotent-Replay` header** | `rest_options_test.go`-style mux test; matches E3 and E4 |
| P4 | `AddMember` retried with the same body answers **409 `ALREADY_A_MEMBER`**, not a replay | Existing service tests cover the duplicate-member path |
| P5 | The change touches only `internal/chatmgmt/{port,app,adapter}`, `internal/firestore`, `internal/domain`, `internal/errmap`, `proto/messaging/v1/chatmgmt.proto` (if a replay field is added), `terraform/modules/firestore`, `docs/adr/ADR-023.md`, `docs/EXECUTION_PLAN.md`, `docs/features/chats-and-members.md` and `docs/work/40/`. **Nothing** in `internal/ingest`, `gateway`, `fanout` or Postgres | `git diff --stat main...` at review |

## 5. The gate M1.4 must meet (plan, verbatim intent)

1. N concurrent same-key group creates → exactly one group, with the refusing mechanism counted (contention versus `AlreadyExists`).
2. Same key, different body → 409, and no second chat.
3. An expired but uncollected key → treated as absent; the key is overwritten.
4. An `AddMember` replay → the existing membership. After removal → 404 with the replay header, and no re-add.
5. Over REST: first create 201; replay 200 + `X-Idempotent-Replay: true`.

## 6. Unknowns, and what live data would add

- **Which mechanism refuses concurrent same-key creates.** By analogy E5 says contention, but only a live run counts. Needs a deploy (gate 1).
- **TTL collection lag** for `rest_idempotency_keys`. Firestore says "typically within 24 hours"; not measured here.
- **Latency cost** of the extra key read per guarded request. No baseline: no live traces of `CreateChat` exist in the committed evidence with per-span timing.
- **The false-409 rate across deploys** (ADR-006 v1.2 accepted risk): unmeasurable in a lab with rare deploys.

## Changelog

| Date | Change |
|---|---|
| 2026-11-29 | Context stage for #40. |
