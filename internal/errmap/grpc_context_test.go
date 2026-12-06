package errmap_test

import (
	"context"
	"errors"
	"fmt"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/status"

	"github.com/aelexs/realtime-messaging-platform/internal/domain"
	"github.com/aelexs/realtime-messaging-platform/internal/errmap"
)

// TestToGRPCStatusContextRule pins #70's rule (Alexis, 2026-11-30, D1 a with
// its condition, D2 a). Whether a cancellation is the caller's is decided by
// the request's own context:
//   - request context done: a cancellation (Go context.Canceled, or a
//     downstream gRPC status with codes.Canceled) is CANCELLED, a deadline (Go
//     or downstream) is DEADLINE_EXCEEDED, and either wins over a joined domain
//     error;
//   - otherwise: domain mappings first; then a deadline of either form is
//     DEADLINE_EXCEEDED; a cancellation of either form stays INTERNAL (a server
//     error), and so does every other downstream code.
//
// Each error is wrapped once with %w, the way the stores and services return it.
func TestToGRPCStatusContextRule(t *testing.T) {
	live := context.Background
	cancelled := func() context.Context {
		ctx, cancel := context.WithCancel(context.Background())
		cancel()
		return ctx
	}
	expired := func() context.Context {
		ctx, cancel := context.WithDeadline(context.Background(), time.Now().Add(-time.Second))
		t.Cleanup(cancel)
		return ctx
	}
	wrap := func(err error) error { return fmt.Errorf("list chats: %w", err) }

	goCanceled := wrap(context.Canceled)
	goDeadline := wrap(context.DeadlineExceeded)
	downCanceled := wrap(status.Error(codes.Canceled, "firestore: context canceled"))
	downDeadline := wrap(status.Error(codes.DeadlineExceeded, "firestore: deadline exceeded"))
	downDenied := wrap(status.Error(codes.PermissionDenied, "firestore: missing permission"))
	joinedCanceled := wrap(errors.Join(context.Canceled, domain.ErrUnavailable))
	joinedDownDeadline := wrap(errors.Join(status.Error(codes.DeadlineExceeded, "redis: timeout"), domain.ErrUnavailable))
	domainOnly := wrap(domain.ErrNotFound)

	tests := []struct {
		name string
		ctx  func() context.Context
		err  error
		want codes.Code
	}{
		// Request context done: the caller's cancellation or deadline wins.
		{"cancelled request, Go Canceled", cancelled, goCanceled, codes.Canceled},
		{"cancelled request, downstream Canceled", cancelled, downCanceled, codes.Canceled},
		{"cancelled request, joined Canceled + Unavailable (D2)", cancelled, joinedCanceled, codes.Canceled},
		{"expired request, Go DeadlineExceeded", expired, goDeadline, codes.DeadlineExceeded},
		{"expired request, downstream DeadlineExceeded", expired, downDeadline, codes.DeadlineExceeded},
		{"expired request, joined downstream deadline + Unavailable (D2)", expired, joinedDownDeadline, codes.DeadlineExceeded},
		{"cancelled request, a domain error stays the domain code", cancelled, domainOnly, codes.NotFound},
		{"cancelled request, downstream PermissionDenied stays INTERNAL", cancelled, downDenied, codes.Internal},

		// Request context live: not the caller's doing.
		{"live request, downstream Canceled stays a server error (D1 condition)", live, downCanceled, codes.Internal},
		{"live request, Go Canceled stays a server error (D1 condition, both forms)", live, goCanceled, codes.Internal},
		{"live request, downstream DeadlineExceeded (D1 a)", live, downDeadline, codes.DeadlineExceeded},
		{"live request, Go DeadlineExceeded (D1 a)", live, goDeadline, codes.DeadlineExceeded},
		{"live request, joined Canceled + Unavailable: the domain error (D2)", live, joinedCanceled, codes.Unavailable},
		{"live request, joined downstream deadline + Unavailable: the domain error (D2)", live, joinedDownDeadline, codes.Unavailable},
		{"live request, downstream PermissionDenied stays INTERNAL", live, downDenied, codes.Internal},
		{"live request, a domain error", live, domainOnly, codes.NotFound},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := errmap.ToGRPCStatus(tt.ctx(), tt.err)
			assert.Equal(t, tt.want, got.Code())
		})
	}
}

// TestToGRPCStatusKeepsDownstreamDetailOut: a mapped cancellation or deadline
// carries a generic message, never the downstream one (the existing rule that
// internal error details are not exposed to clients).
func TestToGRPCStatusKeepsDownstreamDetailOut(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	cancel()
	for _, err := range []error{
		fmt.Errorf("list chats: %w", status.Error(codes.Canceled, "firestore: projects/secret-project/databases/x")),
		fmt.Errorf("list chats: %w", status.Error(codes.DeadlineExceeded, "firestore: projects/secret-project/databases/x")),
	} {
		got := errmap.ToGRPCStatus(ctx, err)
		assert.NotContains(t, got.Message(), "secret-project")
		assert.NotContains(t, got.Message(), "firestore")
	}
}

// TestToGRPCStatusNilContextIsLive: a nil context is treated as live, not a
// panic. Handlers pass their request context, but a refusal path that lost it
// must still map the error.
func TestToGRPCStatusNilContextIsLive(t *testing.T) {
	//nolint:staticcheck // SA1012: the nil context is the case under test.
	got := errmap.ToGRPCStatus(nil, fmt.Errorf("x: %w", status.Error(codes.Canceled, "downstream")))
	assert.Equal(t, codes.Internal, got.Code())
}

// TestToGRPCErrorKeepsTheDomainError is the contract #44 T2's REST error
// handler reads: a domain-mapped error keeps its status exactly (the gRPC wire
// and grpc-gateway's default body are unchanged) and unwraps to the domain
// error; a status the request context decided unwraps to nothing.
func TestToGRPCErrorKeepsTheDomainError(t *testing.T) {
	t.Run("domain mapped", func(t *testing.T) {
		err := errmap.ToGRPCError(context.Background(), domain.ErrNotMember)

		st, ok := status.FromError(err)
		require.True(t, ok)
		assert.Equal(t, codes.PermissionDenied, st.Code())
		assert.Equal(t, domain.ErrNotMember.Error(), st.Message())
		assert.Equal(t, status.New(codes.PermissionDenied, domain.ErrNotMember.Error()).Err().Error(), err.Error())
		assert.ErrorIs(t, err, domain.ErrNotMember)
		assert.Equal(t, "NOT_MEMBER", errmap.ToHTTPError(err).Code)
	})

	t.Run("decided by the request context", func(t *testing.T) {
		ctx, cancel := context.WithCancel(context.Background())
		cancel()

		err := errmap.ToGRPCError(ctx, fmt.Errorf("%w: %w", domain.ErrNotMember, context.Canceled))

		assert.Equal(t, codes.Canceled, status.Code(err))
		assert.NotErrorIs(t, err, domain.ErrNotMember)
	})

	t.Run("internal", func(t *testing.T) {
		err := errmap.ToGRPCError(context.Background(), errors.New("db down"))

		assert.Equal(t, codes.Internal, status.Code(err))
		assert.Nil(t, errors.Unwrap(err))
	})
}
