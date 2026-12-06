---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#74
created: 2026-12-06
---
# Work item 74: review against the ticket

**Spec source:** issue #74, which is section "T2 (#74)" of #44's spec (rev 2, D1-D7 answered). **Diff:** PR #125, `origin/main (6fd37e6)...bcbc34e`.
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec extract, diff, PR body, lenses (plus hooks-and-checks K1-K5; read-only access to the worktree at bcbc34e and to PR #125's check runs). **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Present. The extract's Context section is empty (headings only); E1-E7 are cited but not reproduced. That does not block T2: the T2 row, D4 a, D5 a and D6 are self-contained. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. D1-D7 all `cited`, D4-D7 with the 2026-12-05 answers comment. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. DoD 2 and 3 are T2's, row D names the ADR-006 amendment. |

**Grade:** usable with one gap. ADR-006's own §1.6 code table (`NOT_A_MEMBER`, `FORBIDDEN`) is not in any ticket's document list: T2's amendment covers §1.5 only, and T3 amends ADR-002/-004/-005/-008/-013/-016 and RS-04 but not ADR-006, yet measurement 4 (T3) counts `docs/adr`, which includes ADR-006. See N1.

## Diff stat

`git diff --stat origin/main...bcbc34e`: 14 files, +394 / -20.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Handler | `internal/chatmgmt/port/rest_error.go` (new), `rest_options.go` | yes (DoD 2 names `rest_options.go`; the handler is split into its own file) |
| Domain-error carrier | `internal/errmap/grpc.go` | not named in the spec; needed because the gateway handler only sees the gRPC error (see claim 5). Justified, scoped, behaviour-neutral on the wire (verified below) |
| Config + wiring | `internal/config/config.go`, `cmd/chatmgmt/main.go`, `.env.example` | yes (DoD 2, D5 a) |
| Tests | `rest_error_test.go` (new), `grpc_context_test.go`, `config_test.go`; call-site updates in `replay_status_test.go`, `rest_options_test.go`, `rpc_method_label_test.go` | yes |
| Docs | `docs/adr/ADR-006.md` | yes (DoD 3, row D) |
| Module | `go.mod` (genproto `googleapis/rpc` indirect to direct) | yes, no new module |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `2a8acaa` | Work item `red-execute-1.log`: `TestRESTErrorBody/flag_on/{not_member,forbidden,already_member,internal}` fail at `rest_error_test.go:113` (no `error` object), `flag_on_gateway_error` fails; `flag_off` passes; `internal/config` ok | yes, `2a8acaa` precedes `93962c8`. Note: `config.go` and `TestConfigRESTErrorEnvelope` land in the red commit and pass there, so only the handler is red-first; the spec requires red-first only for `flag_on`, so this is met |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| 1. A `runtime.WithErrorHandler` in `ServeMuxOptions` | `rest_options.go:17` `runtime.WithErrorHandler(restErrorHandler(restErrorEnvelope))` | holds |
| 2. Flag off: the default body, byte for byte | `rest_error.go:130-133` returns `runtime.DefaultHTTPErrorHandler` itself, which is what `NewServeMux` installs by default (grpc-gateway v2.30.0 `mux.go`), so every path that reaches `mux.errorHandler` (handler errors, `DefaultRoutingErrorHandler` 404/405/400, `MalformedSequenceError`) is unchanged. The one input that did change is the error value: `ToGRPCError` now returns `*domainStatusError`. `DefaultHTTPErrorHandler` reads it through `status.Convert`, and grpc-go v1.83.2 `status.FromError` type-asserts `GRPCStatus()` first and returns the same `*Status` unchanged (no message rewrite, which only happens on the `errors.As` branch). The extra `errors.As(err, &*HTTPStatusError)` now walks into the domain error chain, and no domain error wraps an `HTTPStatusError`. Reviewer probe (scratch copy, not committed): `DefaultHTTPErrorHandler` on `ToGRPCError(e)` and on the pre-PR `ToGRPCStatus(e).Err()` gives equal status, headers and body for `ErrNotMember`, `ErrForbidden`, `ErrUnauthorized` and a plain error | holds |
| 3. Flag on: `ErrNotMember` gives 403, `error.code` `NOT_MEMBER` and top-level `code` 7; `ErrForbidden` gives `PERMISSION_DENIED` | `rest_error_test.go:287-288, 310, 314`; `envelopeFor` `rest_error.go:153-163` | holds |
| 4. `error` is `{code, message}` only, no `request_id` (D4 a) | `restError` `rest_error.go:143-146`; `assert.Len(envelope, 2)` `rest_error_test.go:316` | holds |
| 5. The code comes from `errmap.ToHTTPError` | `rest_error.go:159`. `ToHTTPError` matches by `errors.Is`, so it needs the domain error, which `*domainStatusError.Unwrap()` supplies (`grpc.go:157-159`). Statuses decided by the context, a deadline or INTERNAL stay plain `status` errors (`grpc.go:144-146`), so they fall back to the canonical name. `httpMappings` and `grpcMappings` list domain errors in the same order, so a joined error picks the same domain error in both | holds |
| 6. Status, headers, trailers unchanged with the flag on | `envelopeMarshaler` only overrides `Marshal` (`rest_error.go:167-193`); `ContentType` and the rest come from the embedded marshaler; `DefaultHTTPErrorHandler` still decides the status and the `WWW-Authenticate` header. Tested for status and content type (`rest_error_test.go:297-299`) | holds |
| 7. Wire behaviour elsewhere unchanged (gRPC) | Every caller of `ToGRPCError` is in `internal/chatmgmt/port` (`chat_handler.go`, `auth_handler.go`, `authenticated_chat.go`). Their errors go either to the in-process gateway or to the grpc-go server, which reads them with `status.FromError` (type-assert first, same `*Status`). `otelgrpc`'s stats handler (`internal/server/instrument.go:29`) sees the status, not the error. Nothing in the repo runs `errors.Is`/`errors.As` on a `ToGRPCError` result: `isReplay` (`idempotency.go:101-103`) runs on the raw domain error before conversion (`chat_handler.go:78-81`) | holds |
| 8. Env binding `CHATMGMT_REST_ERROR_ENVELOPE`, default false | `config.go` `ChatMgmtConfig.REST.Error.Envelope` (`koanf:"rest"/"error"/"envelope"`); `Load` lowercases and turns every `_` into `.` (`config.go:207-209`), so the variable reaches `chatmgmt.rest.error.envelope`; `cmd/chatmgmt/main.go:193` passes it in. `TestConfigRESTErrorEnvelope` (`config_test.go:462-478`) covers unset and `true`. Reviewer probe: `yes` and `off` make `Load` fail (`strconv.ParseBool`), so startup refuses (fail closed, K1); `""` is false; `1`/`TRUE` are true | holds |
| 9. No security-relevant detail added to the body | `error.message` is `s.Message()`, the same string the top-level `message` already carries (`rest_error.go:162`); INTERNAL stays `"internal error"` (`grpc.go:153`, tested at `rest_error_test.go:291`). No new disclosure. (The pre-existing detail in a 401 message is noted under Raise the bar) | holds |
| 10. Measurement 2: `error.code` `NOT_MEMBER` with top-level `code` 7 | `TestRESTErrorBody/flag_on/not_member`; ran `go test -race ./internal/chatmgmt/port/ ./internal/errmap/ ./internal/config/` on a copy of bcbc34e: all ok. CI `Unit Tests` SUCCESS on bcbc34e | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 2 | The handler adds `error.code` behind the flag, default off; red-first proof | `rest_options.go:17`, `rest_error.go`, `config.go`; red `2a8acaa` with `red-execute-1.log` in the work item (local run, not a public link) | yes |
| 3 | ADR-006 amendment: additive shape, flag, deprecation of the top-level keys, the D6 case | `docs/adr/ADR-006.md` v1.4: the header (`Amended`, `Published` v1.4), new text after the §1.5 field table (three steps; flag; "deprecated from v1.4"; "No external consumer of the REST error body is known, so no calendar deprecation window applies"), Changelog row v1.4 with Reason, Evidence and "Security change: no". `scripts/adr-amendment-check.sh origin/main HEAD` gives `adr-amendment-check: passed (1 ADR(s))` (rerun by the reviewer); CI `adr-amendment` SUCCESS | yes |
| D | Documents: ADR-006 amendment (T2; vault-first, published byte-identical) | The vault copy (`Realtime Messaging Platform/adr/ADR-006.md`) and the repo's `docs/adr/ADR-006.md` at bcbc34e are byte-identical (`diff` empty). The amendment's text matches the code: flag name, additive body, `error.code` from the catalogue / `http.go`, canonical-name fallback (`code.Code_name`), HTTP status unchanged, no `details`/`request_id`. Only an addition and the header line change; no earlier text was rewritten. One inconsistency inside the ADR: see N1 | yes |

## Public artifacts

| Artifact | Check | Result |
|---|---|---|
| PR body (as posted on PR #125) | No local paths, private-notes paths or wiki-links; `scripts/public-artifact-check.sh` on the body: clean | clean |
| Diff | Same grep over `diff.patch`: no match. The ADR's "maintainer's private design vault" wording is the existing published convention, not a path | clean |
| PR title | `feat(chatmgmt): …` (scope fixed after the first `pr-title-check` failure; the rerun at 18:55:08Z is SUCCESS) | clean |

## ADR amendments

| ADR | Version | Check | Result |
|---|---|---|---|
| ADR-006 | v1.3 to v1.4 | Header `Amended` and `Published` updated; Changelog row with Reason, Evidence (issue link with comment anchor), Security change: no; additions only, no struck text needed; `adr-amendment-check.sh` passes locally and in CI | ok |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no key types in the diff |
| L2 A PR claim without a link to its source | no | every checkable sentence has a link (commit, issue comment, blob at bcbc34e, checks page) or a `(no link: a local run, recorded in the work item)` escape (How Tested, red and green) |
| K1-K5 (hooks-and-checks) | no | K1: an unexpected flag value fails `Load` (probe above), and a non-object error body is refused (`rest_error.go:181-186`, `TestEnvelopeMarshalerRefusesANonObject`). K2-K5 (make, shell sequences, check order) don't apply to this diff |

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | ADR-006 v1.4 now contradicts itself: the new §1.5 text gives `"error": {"code": "NOT_MEMBER", …}` and names the catalogue's codes, while §1.6's table, two headings later, still says `NOT_A_MEMBER` and `FORBIDDEN`. No ticket lists ADR-006 §1.6 (T3's list leaves out ADR-006), but measurement 4 (T3) counts `docs/adr`. Either add a sentence to v1.4 saying `error.code` follows the catalogue and §1.6 is reconciled in T3, or add ADR-006 §1.6 to T3's list explicitly | `docs/adr/ADR-006.md` §1.5 v1.4 text vs §1.6; spec T3 row and measurement 4 | for Alexis: T3 scope |
| N2 | nice-to-have | `envelopeFor` names a domain code for **any** error that unwraps to a domain error, not only for what `ToGRPCError` mapped. A handler that returned a raw domain error would answer `500` with top-level `code` 2 but `error.code` `NOT_MEMBER` (reviewer probe). Every handler converts today, so this can't happen yet, but the invariant stated in `grpc.go:139-140` ("no caller names a code the client was not given") holds only by convention. Check that the error is a `*domainStatusError` (`errors.As`, exported or through an errmap helper) before using `ToHTTPError` | `rest_error.go:159`; probe `raw env=true -> 500 {"code":2,…,"error":{"code":"NOT_MEMBER",…}}` | optional |
| N3 | nice-to-have | Re-marshaling through `encoding/json` HTML-escapes the old values when the flag is on (`<`, `>`, `&` become `<`, `>`, `&`) and drops protojson's whitespace. The JSON values are equal, so "values unchanged" is true, but the Trade-offs bullet mentions only the key order. Use an encoder with `SetEscapeHTML(false)`, or name it in the trade-off | probe: off `"message":"x <b>&: …"`, on `"message":"x <b>&: …"` | optional |
| N4 | nice-to-have | `flag_off` builds its expected body through the new `ToGRPCError` (`rest_error_test.go:258`), so it proves the handler is the default but not that the wrapper leaves the bytes unchanged. Building `want` from `errmap.ToGRPCStatus(ctx, err).Err()` (the pre-PR value) would prove both in one assertion. The reviewer probe confirms they are equal today | `rest_error_test.go:250-260` | optional |
| N5 | nice-to-have | Untested edges of claims that do hold: (a) a flag-on REST response for a context-decided status (`CANCELLED`/`DEADLINE_EXCEEDED` naming via `code.Code_name`); (b) `TestConfigRESTErrorEnvelope` doesn't cover an invalid value (`yes`), which fails `Load` today (K1's "unexpected value" fixture) | `rest_error_test.go`, `config_test.go:462-478` | optional |

## Raise the bar (not blocking)

- `envelopeFor` reads `err` before `DefaultHTTPErrorHandler` unwraps `*runtime.HTTPStatusError`. In v2.30.0 such an error only wraps a non-status `MalformedSequenceError`, so both the top-level body and `error` say Unknown. A custom routing handler that wrapped a status error would make `error.code` say `UNKNOWN` while the top-level `code` says the real one. Unwrapping `HTTPStatusError` the same way the default handler does keeps the two in step.
- `ErrDuplicateMessage` would read `409` with `error.code` `DUPLICATE` (http.go lists it as 200). It's unreachable in chatmgmt today (no use under `internal/chatmgmt`). The catalogue/T1 test is the place to flag status-vs-code pairs that disagree between `grpc.go` and `http.go`.
- Pre-existing, not introduced here: `authenticated_chat.go:108` wraps the validator's error with `%w: %w`, so a 401's `message` (and the `WWW-Authenticate` header grpc-gateway sets from it) carries the JWT library's reason text. The envelope only repeats it. Worth a separate look under ADR-015.
- Comment drift in `rest_options.go:9-11`: "Both options correct a default…" now precedes a list of six options.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (ADR-006 v1.4; N1 is a cross-section consistency note, not a missing T2 item)
- [x] Head green: CI on bcbc34e, all checks SUCCESS (`pr-title-check` rerun SUCCESS at 2026-12-06T18:55:08Z after the scope fix), https://github.com/ae-lexs/realtime-messaging-platform/pull/125/checks

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #125 against #74. |

**Verdict: PASS** (no open critical or important findings; N1-N5 nice-to-have).
