# Error catalogue

The one table of error names. For each domain error it gives what every wire returns: the gRPC status, the HTTP status and REST string code, the WebSocket close code and reason, and whether a client may retry. Other documents reference this table instead of listing codes ([#44](https://github.com/ae-lexs/realtime-messaging-platform/issues/44), D2 b).

**A test holds it to the code.** `TestErrorCatalogueMatchesErrmap` (`internal/errmap/catalogue_test.go`) checks every row against what `errmap.ToGRPCStatus`, `errmap.ToHTTPError`, `errmap.ToWebSocketClose` and `domain.IsRetryable` return. It fails when a row disagrees, or when an `Err*` variable in `internal/domain/errors.go` is missing from both tables below. An error in the second table must map exactly as `(any other error)`. To change an error's mapping, change the mapper and this table in the same PR.

## Reading the table

- **Domain error:** the variable in `internal/domain/errors.go`. Errors wrapping it (`fmt.Errorf("…: %w", err)`, `errors.Join`) map the same way, because the mappers match with `errors.Is`, first match wins.
- **gRPC code:** the canonical status name from the [gRPC status codes](https://grpc.github.io/grpc/core/md_doc_statuscodes.html). A cancellation or deadline on the request's own context is decided before this table ([#70](https://github.com/ae-lexs/realtime-messaging-platform/issues/70)), and doesn't appear here.
- **HTTP status / REST code:** from `internal/errmap/http.go`. Every REST error body is exactly ADR-006 §1.5's envelope, `{"error": {"code", "message", "request_id"}}`, and `error.code` is this column's REST code (`internal/chatmgmt/port/rest_error.go`, [#77](https://github.com/ae-lexs/realtime-messaging-platform/issues/77)). An error the REST gateway decides itself, such as a malformed body, takes the gRPC code's canonical name (for example `INVALID_ARGUMENT`). The HTTP status is grpc-gateway's mapping of the gRPC code. grpc-gateway's numeric top-level `code`, `message` and `details` are no longer written, and there is no flag.
- **WebSocket close / reason:** the close code ([RFC 6455 §7.4](https://datatracker.ietf.org/doc/html/rfc6455#section-7.4); 4000–4999 are application codes) and reason from `internal/errmap/websocket.go`.
- **Retry:** `yes` when `domain.IsRetryable` is true: a transient condition that may succeed on retry (ADR-009). `no` means the request won't succeed unchanged. Reconnection rules that aren't retries (such as RS-03's after a slow consumer) are in `docs/CLIENT_PROTOCOL_CONTRACT.md`.

## Catalogue

| Domain error | gRPC code | HTTP status | REST code | WebSocket close | WebSocket reason | Retry |
|---|---|---|---|---|---|---|
| `ErrNotFound` | `NOT_FOUND` | 404 | `NOT_FOUND` | 4004 | `not_found` | no |
| `ErrAlreadyExists` | `ALREADY_EXISTS` | 409 | `ALREADY_EXISTS` | 4009 | `already_exists` | no |
| `ErrDuplicateMessage` | `ALREADY_EXISTS` | 200 | `DUPLICATE` | 4009 | `duplicate_message` | no |
| `ErrUnauthorized` | `UNAUTHENTICATED` | 401 | `UNAUTHENTICATED` | 4001 | `unauthorized` | no |
| `ErrInvalidOTP` | `UNAUTHENTICATED` | 401 | `INVALID_OTP` | 4001 | `invalid_otp` | no |
| `ErrOTPExpired` | `UNAUTHENTICATED` | 401 | `OTP_EXPIRED` | 4001 | `otp_expired` | no |
| `ErrDeviceMismatch` | `UNAUTHENTICATED` | 401 | `DEVICE_MISMATCH` | 4001 | `device_mismatch` | no |
| `ErrInvalidRefreshToken` | `UNAUTHENTICATED` | 401 | `INVALID_REFRESH_TOKEN` | 4001 | `invalid_refresh_token` | no |
| `ErrRefreshTokenReuse` | `UNAUTHENTICATED` | 401 | `REFRESH_TOKEN_REUSE` | 4001 | `refresh_token_reuse` | no |
| `ErrSessionExpired` | `UNAUTHENTICATED` | 401 | `SESSION_EXPIRED` | 4001 | `session_expired` | no |
| `ErrSessionRevoked` | `UNAUTHENTICATED` | 401 | `SESSION_REVOKED` | 4001 | `session_revoked` | no |
| `ErrForbidden` | `PERMISSION_DENIED` | 403 | `PERMISSION_DENIED` | 4003 | `forbidden` | no |
| `ErrNotMember` | `PERMISSION_DENIED` | 403 | `NOT_MEMBER` | 4003 | `not_a_member` | no |
| `ErrInvalidInput` | `INVALID_ARGUMENT` | 400 | `INVALID_ARGUMENT` | 4000 | `invalid_message` | no |
| `ErrMessageTooLarge` | `INVALID_ARGUMENT` | 400 | `INVALID_ARGUMENT` | 4013 | `message_too_large` | no |
| `ErrInvalidContentType` | `INVALID_ARGUMENT` | 400 | `INVALID_ARGUMENT` | 4000 | `invalid_content_type` | no |
| `ErrEmptyID` | `INVALID_ARGUMENT` | 400 | `INVALID_ARGUMENT` | 4000 | `invalid_message` | no |
| `ErrInvalidID` | `INVALID_ARGUMENT` | 400 | `INVALID_ARGUMENT` | 4000 | `invalid_message` | no |
| `ErrInvalidPhoneNumber` | `INVALID_ARGUMENT` | 400 | `INVALID_ARGUMENT` | 4000 | `invalid_phone_number` | no |
| `ErrInvalidOperation` | `FAILED_PRECONDITION` | 400 | `INVALID_OPERATION` | 4000 | `invalid_operation` | no |
| `ErrChatFull` | `FAILED_PRECONDITION` | 400 | `CHAT_FULL` | 4000 | `chat_full` | no |
| `ErrAlreadyMember` | `ALREADY_EXISTS` | 409 | `ALREADY_A_MEMBER` | 4009 | `already_a_member` | no |
| `ErrIdempotencyKeyReused` | `ALREADY_EXISTS` | 409 | `IDEMPOTENCY_KEY_REUSED` | 4009 | `idempotency_key_reused` | no |
| `ErrRateLimited` | `RESOURCE_EXHAUSTED` | 429 | `RATE_LIMITED` | 4029 | `rate_limited` | yes |
| `ErrPhoneRateLimited` | `RESOURCE_EXHAUSTED` | 429 | `PHONE_RATE_LIMITED` | 4029 | `phone_rate_limited` | yes |
| `ErrIPRateLimited` | `RESOURCE_EXHAUSTED` | 429 | `IP_RATE_LIMITED` | 4029 | `ip_rate_limited` | yes |
| `ErrMaxSessionsExceeded` | `RESOURCE_EXHAUSTED` | 429 | `MAX_SESSIONS_EXCEEDED` | 4029 | `max_sessions_exceeded` | yes |
| `ErrSlowConsumer` | `RESOURCE_EXHAUSTED` | 429 | `RESOURCE_EXHAUSTED` | 4029 | `slow_consumer` | no |
| `ErrUnavailable` | `UNAVAILABLE` | 503 | `UNAVAILABLE` | 1013 | `service_unavailable` | yes |
| `(any other error)` | `INTERNAL` | 500 | `INTERNAL` | 1011 | `internal_error` | no |

**Notes on rows:**

- `ErrDuplicateMessage` is a deduplication signal, not a failure (`internal/domain/errors.go`): HTTP 200 with the original message.
- `ErrInvalidOperation`, `ErrChatFull`, `ErrAlreadyMember` and `ErrIdempotencyKeyReused` come from chat-management operations, which today are REST and gRPC only: no WebSocket path raises them yet. Their WebSocket mappings exist (#80) so that a future path never reports them as `1011 internal_error`; the reasons are the REST codes in snake case.
- `(any other error)` is the fallback of all three mappers. Internal detail never reaches a client.

## Domain errors never mapped on their own

| Domain error | Why it has no row |
|---|---|
| `ErrIdempotentReplay` | A marker joined with the error that classifies the response (`ErrNotFound`); the port reads it to set the replay header (ADR-006 §10.4). On its own it maps as `(any other error)`. |
| `ErrConfigRequired` | A startup configuration error. It never reaches a client. |

## References

- [#44](https://github.com/ae-lexs/realtime-messaging-platform/issues/44): one source of error names (decisions D1–D7); this catalogue is its T1, [#73](https://github.com/ae-lexs/realtime-messaging-platform/issues/73).
- gRPC. *Status codes and their use in gRPC*. https://grpc.github.io/grpc/core/md_doc_statuscodes.html
- IETF. *RFC 6455, The WebSocket Protocol*, §7.4 Status Codes. https://datatracker.ietf.org/doc/html/rfc6455#section-7.4
- `internal/errmap/grpc.go`, `http.go`, `websocket.go`; `internal/domain/errors.go`.

## Changelog

| Date | Change |
|---|---|
| 2026-12-05 | Created from the errmap tables at `d4266a8`, with `TestErrorCatalogueMatchesErrmap` (#73, T1 of #44). |
| 2026-12-05 | The test also checks that errors never mapped on their own map as the fallback row (#73, review attempt 1, F1). |
| 2026-12-06 | WebSocket mappings for `ErrInvalidOperation`, `ErrChatFull` (4000) and `ErrAlreadyMember`, `ErrIdempotencyKeyReused` (4009); the note on their missing mapping replaced (#80). |
| 2026-12-11 | Reading the table: the REST body is always the ADR-006 §1.5 envelope carrying the REST code; the note that the code was not on the wire, behind a flag, is replaced (#77, review attempt 1, I1). |
