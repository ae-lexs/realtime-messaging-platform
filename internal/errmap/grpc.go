// Package errmap provides wire protocol mappers for domain errors.
// Per TBD-PR0-2: every domain error has explicit gRPC, HTTP, and WebSocket mappings.
package errmap

import (
	"context"
	"errors"

	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/status"

	"github.com/aelexs/realtime-messaging-platform/internal/domain"
)

// grpcMappings maps domain errors to gRPC status codes.
// Order matters: first match wins (via errors.Is).
//
// Mapping follows gRPC status codes reference:
// https://grpc.github.io/grpc/core/md_doc_statuscodes.html
var grpcMappings = []struct {
	err  error
	code codes.Code
}{
	// Resource errors
	{domain.ErrNotFound, codes.NotFound},
	{domain.ErrAlreadyExists, codes.AlreadyExists},
	{domain.ErrDuplicateMessage, codes.AlreadyExists},

	// Auth errors (ADR-015) — Unauthenticated
	{domain.ErrUnauthorized, codes.Unauthenticated},
	{domain.ErrInvalidOTP, codes.Unauthenticated},
	{domain.ErrOTPExpired, codes.Unauthenticated},
	{domain.ErrDeviceMismatch, codes.Unauthenticated},
	{domain.ErrInvalidRefreshToken, codes.Unauthenticated},
	{domain.ErrRefreshTokenReuse, codes.Unauthenticated},
	{domain.ErrSessionExpired, codes.Unauthenticated},
	{domain.ErrSessionRevoked, codes.Unauthenticated},

	// Permission errors
	{domain.ErrForbidden, codes.PermissionDenied},
	{domain.ErrNotMember, codes.PermissionDenied},

	// Validation errors
	{domain.ErrInvalidInput, codes.InvalidArgument},
	{domain.ErrMessageTooLarge, codes.InvalidArgument},
	{domain.ErrInvalidContentType, codes.InvalidArgument},
	{domain.ErrEmptyID, codes.InvalidArgument},
	{domain.ErrInvalidID, codes.InvalidArgument},
	{domain.ErrInvalidPhoneNumber, codes.InvalidArgument},

	// Chat lifecycle (ADR-006 §4)
	{domain.ErrInvalidOperation, codes.FailedPrecondition},
	{domain.ErrChatFull, codes.FailedPrecondition},
	{domain.ErrAlreadyMember, codes.AlreadyExists},
	{domain.ErrIdempotencyKeyReused, codes.AlreadyExists}, // #40 D1: 409 over REST, like ALREADY_A_MEMBER

	// Rate limiting / resource exhaustion
	{domain.ErrRateLimited, codes.ResourceExhausted},
	{domain.ErrPhoneRateLimited, codes.ResourceExhausted},
	{domain.ErrIPRateLimited, codes.ResourceExhausted},
	{domain.ErrMaxSessionsExceeded, codes.ResourceExhausted},
	{domain.ErrSlowConsumer, codes.ResourceExhausted},

	// Availability
	{domain.ErrUnavailable, codes.Unavailable},
}

// ToGRPCStatus converts a domain error to a gRPC status.
// The returned status can be sent directly to gRPC clients.
//
// ctx is the request's own context. It decides whether a cancellation or a
// deadline is the caller's (#70; Alexis, 2026-11-30, D1 a with its condition
// and D2 a). Both a Go context error and a downstream gRPC status error (a
// Firestore or Redis call cut short) count:
//   - request context done: a cancellation is CANCELLED and a deadline is
//     DEADLINE_EXCEEDED, ahead of any domain error joined with it, so a client
//     that hangs up is not reported as a server fault (the call still fails);
//   - otherwise: the domain mappings first; then a deadline is
//     DEADLINE_EXCEEDED (a downstream timeout is still a server fault); a
//     cancellation the caller didn't make stays INTERNAL.
//
// A nil ctx is treated as live. No downstream code other than these two is
// passed through, and the message never carries downstream detail.
func ToGRPCStatus(ctx context.Context, err error) *status.Status {
	st, _ := toGRPCStatus(ctx, err)
	return st
}

// toGRPCStatus is ToGRPCStatus, also reporting whether the status came from a
// domain mapping (rather than the request context, a deadline or INTERNAL).
func toGRPCStatus(ctx context.Context, err error) (st *status.Status, domainMapped bool) {
	if err == nil {
		return status.New(codes.OK, ""), false
	}
	cancelled, deadline := cancellationOrDeadline(err)
	if ctx != nil && ctx.Err() != nil {
		if cancelled {
			return status.New(codes.Canceled, "request cancelled"), false
		}
		if deadline {
			return status.New(codes.DeadlineExceeded, "deadline exceeded"), false
		}
	}
	for _, m := range grpcMappings {
		if errors.Is(err, m.err) {
			return status.New(m.code, err.Error()), true
		}
	}
	if deadline {
		return status.New(codes.DeadlineExceeded, "deadline exceeded"), false
	}
	// Never expose internal error details to clients
	return status.New(codes.Internal, "internal error"), false
}

// cancellationOrDeadline reports whether err carries a cancellation or a
// deadline, as a Go context error or as a downstream gRPC status anywhere in
// its chain (errors.Join included).
func cancellationOrDeadline(err error) (cancelled, deadline bool) {
	cancelled = errors.Is(err, context.Canceled)
	deadline = errors.Is(err, context.DeadlineExceeded)
	var withStatus interface{ GRPCStatus() *status.Status }
	if errors.As(err, &withStatus) {
		code := withStatus.GRPCStatus().Code()
		cancelled = cancelled || code == codes.Canceled
		deadline = deadline || code == codes.DeadlineExceeded
	}
	return cancelled, deadline
}

// ToGRPCError converts a domain error to a gRPC error (implements error
// interface), deciding cancellations and deadlines by the request context ctx
// (see ToGRPCStatus).
//
// When the status comes from a domain mapping, the returned error also
// unwraps to err: its GRPCStatus is the same status, so the gRPC wire and
// grpc-gateway's default REST body are unchanged, while an in-process caller
// (the REST bridge's error handler, #44 T2) can still find the domain error
// with errors.Is and name it with ToHTTPError. A status decided by the request
// context, a deadline or INTERNAL carries nothing to unwrap, so no caller
// names a code the client was not given.
func ToGRPCError(ctx context.Context, err error) error {
	st, domainMapped := toGRPCStatus(ctx, err)
	if !domainMapped {
		return st.Err()
	}
	return &domainStatusError{st: st, err: err}
}

// domainStatusError is a gRPC status error that keeps the domain error it was
// mapped from.
type domainStatusError struct {
	st  *status.Status
	err error
}

func (e *domainStatusError) Error() string              { return e.st.Err().Error() }
func (e *domainStatusError) GRPCStatus() *status.Status { return e.st }
func (e *domainStatusError) Unwrap() error              { return e.err }

// FromGRPCError extracts the gRPC status code from an error.
// Returns codes.Unknown if the error is not a gRPC status error.
func FromGRPCError(err error) codes.Code {
	if err == nil {
		return codes.OK
	}
	if st, ok := status.FromError(err); ok {
		return st.Code()
	}
	return codes.Unknown
}
