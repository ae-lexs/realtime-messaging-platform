---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#77
created: 2026-12-11
---

# Work item 77: review against the ticket, attempt 2

**Attempt 2** · PR #139 head `7c4cdd3` · fresh-context subagent given the spec (#44 §Tickets T5 and the rows it selects), the diff and the PR body; read-only · 2026-12-11. Attempt 1 (head `8ca0de0`, FAIL on I1, a catalogue line contradicting the code): decision comment https://github.com/ae-lexs/realtime-messaging-platform/issues/77#issuecomment-7609982418.

**Landing condition** (Alexis, 2026-12-10, standard from review attempt 2 on; factory#166 rule (a)): the item merges if the fresh review finds nothing critical and nothing that affects safety (nothing accepted that should be refused, no fail-open); every other finding goes into one follow-up issue, linked from the item. Applied below the review.

**Verdict: FAIL**: 0 critical, 2 important, 4 nice-to-have; 0 safety-related.

Review attempt 2 of PR #139 (ae-lexs/realtime-messaging-platform, work item #77, T5 of #44), head `7c4cdd3`. Fresh context. Read-only.

## What I checked

| Claim / area | Evidence at 7c4cdd3 | Result |
|---|---|---|
| Spec row T5: handler stops writing top-level `code`, `message`, `details` | `internal/chatmgmt/port/rest_error.go`: `envelopeMarshaler.Marshal` ignores grpc-gateway's status object and returns `json.Marshal(envelope{Error: m.env})`. grpc-gateway v2.30.0 `DefaultHTTPErrorHandler` (runtime/errors.go) still sets status, Content-Type, `WWW-Authenticate`, metadata headers and trailers; only `Marshal`'s output changes. Routing errors (404/405) go through the same handler | holds |
| Spec row T5: flag and its off path removed | `git grep -i 'REST_ERROR_ENVELOPE\|rest.error.envelope'` at head: only ADR-006 history (L5, L288, L289, changelog), evidence log `rest-error-envelope-flow.log` + README row, and `docs/work/{74,76}` reviews. No code, config, `.env.example` or overlay reference. `ChatMgmtConfig` has no `REST` field; `ServeMuxOptions()` takes no argument; all 8 call sites updated | holds |
| Spec row T5: ADR-006 amendment closes the deprecation | ADR-006 v1.7 (L5-L6 header, L289 step 3, L291 "When the contract step runs", L2914 changelog row) | holds, but see I2 (one evidence sentence is false) |
| Entry check D6 / measurement 6 | Re-ran the spec regex at `437cb44`: 20 hits, matching the PR body and manifest. But the regex misses jq object shorthand: `scripts/m1.4-flow.sh` L134, L163, L188, L205 read the top-level keys with `jq -c '{code, message}'` | **does not hold**, see I2 |
| Test plan: `TestRESTErrorBody` rewritten | `rest_error_test.go`: 5 envelope_only cases (both 403s, 409, 401, 500) assert keys == `["error"]`, `error.code`, `error.message`, status == grpc-gateway's, Content-Type == grpc-gateway's; `request_id` subtest asserts the exact 3-key map; `gateway_error` asserts `INVALID_ARGUMENT` and keys `["error"]` | holds |
| Red commit fails for the right reason | PR comment issuecomment-7609841973: 7 failures, each `actual: [code details error message]` | holds |
| Removed tests guarded removed code only | `TestConfigRESTErrorEnvelope` (config field removed); `flag_off*` subtests (off path removed); `TestEnvelopeMarshalerRefusesANonObject` replaced: the marshaler no longer parses the wrapped body, so the non-object refusal has nothing to guard | holds, not a weakened check |
| `adr-amendment` check | `gh pr checks 139`: `adr-amendment` pass; 22/22 checks pass on `7c4cdd3` | holds |
| Measurement 5 (`chat-flow.sh` 5a) | `scripts/chat-flow.sh` L176-L179: `jq -c 'keys' == '["error"]'`, stricter than the spec's `has("code") == false`. Live run is post-merge (dev, paid) | code holds; live run pending (verify) |
| DoD 6 | Entry check logged in the work item's manifest before any code change; keys gone; flag removed; ADR-006 amended; flow log pending verify | holds except the entry check's completeness (I2) |
| DoD row D: ADR-006 vault-first, published byte-identical | `diff` of the ADR-006 source copy against `docs/adr/ADR-006.md` at head: identical | holds |
| ADR-006 v1.7 amendment form | Dated (2026-12-11), versioned (v1.7), reason, evidence (3 links), **Security change: no**; original step 3 and "When the contract step runs" text kept, v1.7 text appended; steps 1-2 kept as history | holds |
| Attempt 1's I1: `docs/ERROR_CATALOGUE.md` L11 | Now: "Every REST error body is exactly ADR-006 §1.5's envelope ... there is no flag." Changelog row added (L77) | fixed |
| Attempt 1's N1: `docs/EXECUTION_PLAN.md` L151, `docs/features/chats-and-members.md` L173 | Both old sentences struck (`~~`) with a dated "Resolved" note; plan bumped to v2.12 with a changelog row (L408) | fixed |
| Sweep of `docs/` for the old body described as current | `git grep` over `docs/` (excluding `docs/work`, `docs/artifacts`) for grpc-gateway default/own body, numeric code, not on the wire, behind a flag, flag on/off, `"code": 7`, top-level `code`, envelope, `#44`, `#74`, `"code"`. Remaining hits are dated history: ADR-006 L5, L285, L287-L288, L2915-L2917; ERROR_CATALOGUE L77; EXECUTION_PLAN L407 (v2.11 row); struck text at EXECUTION_PLAN L151 and chats-and-members L173. `docs/tbd/PR0-DECISIONS.md` L345-L359 says the gRPC→HTTP *status* mapping is grpc-gateway's default, which still holds. `docs/features/README.md` L49 "envelope" is the success-response envelope (EXECUTION_PLAN L134-L135) | no remaining current-tense line in `docs/` |
| Same sweep outside `docs/` | `api/v1/openapi.swagger.json` (I1); `internal/errmap/grpc.go` L136-L138 and `internal/errmap/grpc_context_test.go` L114-L116 comments (N1) | **found**, see I1, N1 |
| PR body (L2): every claim links its source | All checkable claims carry a link or `(no link: reason)`. No vault path, wiki-link, local path or private note name | holds |
| PR body: every link resolves | 29 URLs: all HTTP 200. Comment anchors checked with `gh api`: 7430114087 (#44 D4-D7, D6 as cited), 7609319546 (#76 live gate PASS), 7609982418 (attempt 1 FAIL, I1), 7609841973 (red output) all exist and say what the body claims. `otp-reissue-probe.sh#L51` at `437cb44` and `8ca0de0` is the `.error.code // .code // .message` line. Code links at `8ca0de0` match head (7c4cdd3 changes 3 doc files only) | holds |
| PR body vs code | Accurate except "The only readers of a top-level key were the T2 test ... and `scripts/otp-reissue-probe.sh` L51" (How Tested, first bullet): false, see I2 | **does not hold** |
| Safety | `Marshal` can't fail on a struct of strings, so grpc-gateway's numeric fallback body (`{"code": 13, ...}`) is unreachable in practice. Message: `s.Message()`, unchanged from the default body; the INTERNAL path says "internal error" (tested). `request_id` only from context, which is a canonical UUID since v1.5. No guard, check or test weakened | no safety finding |
| Lens L1 (crypto key equality) | No key types in the diff | n/a |

## Findings

### I1. Important. Safety: no. The committed OpenAPI spec still documents the removed body

- **Where:** `api/v1/openapi.swagger.json`, `definitions.rpcStatus` (`code` int32, `message`, `details`), used as the `default` error response of all 15 operations (for example `/v1/chats/{chatId}/unmute` POST). Generated by `proto/buf.gen.openapi.yaml` (protoc-gen-openapiv2); last changed in `7ab5429` (#32).
- **Defect:** after this PR, no REST error body has that shape. Every body is `{"error": {code, message, request_id}}`. The OpenAPI file is the API's published contract (ADR-014 L128 and L1305: OpenAPI "enables automatic documentation and client generation"). A client generated from it reads the top-level `code`, which is exactly the breaking case D6 guards against. Before T5 the default (flag-off) body matched `rpcStatus`, so this PR introduces the contradiction. Attempt 2's sweep was limited to `docs/`, so it missed this file.
- **Fix:** have protoc-gen-openapiv2 describe the envelope. Either add an `openapiv2_swagger` file option whose `responses` map `default` to a schema for `{error: {code, message, request_id}}`, or set `disable_default_errors=true` and declare that response. Then regenerate `api/v1/openapi.swagger.json` in this PR. At minimum, if regeneration is deferred, file an issue and say in the PR body that the spec is stale.

### I2. Important. Safety: no. The entry check missed a reader of the top-level keys, and ADR-006 v1.7 and the PR body record it as clean

- **Where:** `scripts/m1.4-flow.sh` L134, L163, L188, L205 (`jq -c '{code, message}' "${R}"`, top-level keys). The false claims: ADR-006 L291 (v1.7: "no reader of the top-level keys was found in the repository"); PR body, How Tested bullet 1 ("The only readers of a top-level key were the T2 test this PR rewrites and `scripts/otp-reissue-probe.sh` L51"); the work item's manifest entry-check row.
- **Defect:** D6 requires "a check that nothing reads the old top-level keys". Measurement 6's regex (`\.code\b|\["code"\]|...`) doesn't match jq's object-construction shorthand `{code, message}`, so the check reported clean while a reader existed. The reader is display-only: the script's assertions grep the whole body (L136, L190), so it still passes. But after this PR its evidence lines print `{"code":null,"message":null}` for the 409 and 403s, so the M1.4 gate log silently loses the error code. The ADR now asserts a fact the repo contradicts.
- **Fix:** change the four lines to `jq -c '.error | {code, message}'` (or `jq -c .error`). Then correct the record. ADR-006 is amended at its source first, so add a dated clarifying note there and publish it byte-identical (for example: "m1.4-flow.sh's log lines read the top-level keys, display only; moved to `error` in #77"). Correct the PR body's How Tested bullet, and add a manifest note. Widen the reader search, for example `git grep -n -E "\{ *code|has\(\"code\"\)|\.\[\"code\"\]"`.

### N1. Nice-to-have. Safety: no. Stale code comments still say grpc-gateway's default REST body

- **Where:** `internal/errmap/grpc.go` L136-L138 ("so the gRPC wire and grpc-gateway's default REST body are unchanged ... the REST bridge's error handler, #44 T2") and `internal/errmap/grpc_context_test.go` L114-L116 (same wording). `internal/chatmgmt/port/rest_options_test.go` L76-L77 still credits the error handler to "#44 T2" only.
- **Defect:** the REST body is no longer grpc-gateway's default. What stays unchanged is the gRPC status the handler receives.
- **Fix:** reword to "the gRPC wire and the status the REST error handler reads are unchanged", and cite #77 beside #74.

### N2. Nice-to-have. Safety: no. ERROR_CATALOGUE L11 now contradicts its own `ErrDuplicateMessage` row

- **Where:** `docs/ERROR_CATALOGUE.md` L11 ("The HTTP status is grpc-gateway's mapping of the gRPC code") vs L20 (`ErrDuplicateMessage`, `ALREADY_EXISTS`, HTTP **200**, `DUPLICATE`) and the note at L54.
- **Defect:** grpc-gateway maps `ALREADY_EXISTS` to 409, not 200. If this error ever reached the REST bridge, the wire would be 409 with `error.code` `DUPLICATE`, not the 200 the row states. It is not reachable on the chatmgmt REST surface today, as far as I can tell (message send is WebSocket; `GetMessages` is unimplemented). Unknown for future REST message endpoints.
- **Fix:** scope L11's sentence ("on the chatmgmt REST bridge, the HTTP status is grpc-gateway's mapping...; `ErrDuplicateMessage` is not served there"), or note the exception at L54.

### N3. Nice-to-have. Safety: no. ADR-006 §1.5's v1.4 lead-in still says "today's body"

- **Where:** `docs/adr/ADR-006.md` L285 ("...so that no step breaks a client reading today's body").
- **Defect:** v1.7 step 3 explains that step 1's "Today" means before v1.7, but L285's "today's body" is not covered by that note. It is dated v1.4 text, so this is acceptable as history. A reader landing on the paragraph could still take it as current.
- **Fix:** widen the v1.7 note to cover "today" anywhere in the v1.4 text of §1.5 (source copy first).

### N4. Nice-to-have. Safety: no. A fallback that would still emit the numeric body exists, though it is unreachable

- **Where:** grpc-gateway v2.30.0 `DefaultHTTPErrorHandler` writes `{"code": 13, "message": "failed to marshal error message"}` if `Marshal` fails, and `{"code": 13, "message": "failed to rewrite error message"}` if the forward-response rewriter fails. `rest_error.go` relies on `DefaultHTTPErrorHandler`.
- **Defect:** both are unreachable today: `json.Marshal` of a struct of strings does not fail, and no `WithForwardResponseRewriter` is installed. ERROR_CATALOGUE L11 and ADR-006 v1.7 say "every REST error body". No action is strictly needed.
- **Fix (optional):** a one-line comment in `rest_error.go` recording why the fallback can't fire, so a future rewriter option doesn't silently reintroduce the numeric body.

## Raise the bar

- Make measurement 6 a check, not a grep read by eye: a `script-test` that fails if any script or test reads a REST error body's top-level `code`/`message`/`details` in any jq form (`.code`, `{code}`, `has("code")`, `.["code"]`). I2 shows the regex form misses real readers.
- Add an OpenAPI drift check: regenerate `api/v1/openapi.swagger.json` in CI and fail on diff. A test could also assert that the spec's error schema has the envelope's shape.
- Add a test that each catalogue row's HTTP status equals `runtime.HTTPStatusFromCode` of its gRPC code (or lists the exceptions), now that ERROR_CATALOGUE L11 asserts it.
- File the `otp-reissue-probe.sh` `.code` fallback removal as its own small issue, so the dead branch is tracked rather than only mentioned in Trade-offs.
- `docs/features/README.md` L49 and `docs/EXECUTION_PLAN.md` L134: say "success-response envelope (`chats`/`page`)" so "envelope" isn't confused with the error envelope this PR finishes.
- `docs/tbd/PR0-DECISIONS.md` L345-L359 ("We use this default mapping rather than customizing"): still true for the status mapping, but add that the body is customised (ADR-006 §1.5, #77).
- Extend future doc sweeps beyond `docs/` (generated API specs, code comments). Attempt 2's sweep was correct for `docs/` but missed I1.

## Landing decision

Rule (a) applied: 0 critical, 0 safety-related, so #77 lands. I1 (the generated OpenAPI spec still documents the old error schema) and I2 (four display-only `jq` lines in `scripts/m1.4-flow.sh` read the removed keys) are important but neither accepts what should be refused nor fails open; with N1-N4 and the raise-the-bar list they go to the one follow-up issue, https://github.com/ae-lexs/realtime-messaging-platform/issues/142. The PR body's entry-check claim that I2 contradicts is corrected before the merge.
