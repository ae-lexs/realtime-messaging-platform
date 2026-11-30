package port_test

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"fmt"
	"log/slog"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/metadata"
	"google.golang.org/grpc/status"

	messagingv1 "github.com/aelexs/realtime-messaging-platform/gen/messaging/v1"
	"github.com/aelexs/realtime-messaging-platform/internal/auth"
	"github.com/aelexs/realtime-messaging-platform/internal/chatmgmt/app"
	"github.com/aelexs/realtime-messaging-platform/internal/chatmgmt/port"
	"github.com/aelexs/realtime-messaging-platform/internal/domain"
	"github.com/aelexs/realtime-messaging-platform/internal/domain/domaintest"
)

// failingReader answers ListUserChats with a fixed error: the downstream
// failure a handler maps. The other reads are never reached on this path.
type failingReader struct{ err error }

func (r failingReader) GetChat(context.Context, string) (app.ChatRecord, error) {
	return app.ChatRecord{}, r.err
}

func (r failingReader) GetMembership(context.Context, string, string) (app.MemberRecord, error) {
	return app.MemberRecord{}, r.err
}

func (r failingReader) ListMembers(context.Context, string) ([]app.MemberRecord, error) {
	return nil, r.err
}

func (r failingReader) ListUserChats(context.Context, string) ([]app.MemberRecord, error) {
	return nil, r.err
}

func (r failingReader) GetChats(context.Context, []string) (map[string]app.ChatRecord, error) {
	return nil, r.err
}

// chain builds the production wiring, AuthenticatedChatServer over
// ChatHandler over ChatService, with a reader that fails with err, and returns
// it with a valid bearer token.
func chain(t *testing.T, err error) (*port.AuthenticatedChatServer, string) {
	t.Helper()
	key, kerr := rsa.GenerateKey(rand.Reader, 2048)
	require.NoError(t, kerr)
	clock := domaintest.NewFakeClock(time.Date(2026, 11, 30, 12, 0, 0, 0, time.UTC))
	keyStore := auth.NewStaticKeyStore(key, "test-key-001")
	minter := auth.NewMinter(auth.MinterConfig{
		KeyStore: keyStore, AccessTTL: time.Hour, Issuer: "messaging-platform", Audience: "messaging-api", Clock: clock,
	})
	validator := auth.NewValidator(auth.ValidatorConfig{
		KeyStore: keyStore, Issuer: "messaging-platform", Audience: "messaging-api", Clock: clock,
	})
	minted, merr := minter.MintAccessToken(domain.GenerateUserID().String(), domain.GenerateSessionID().String())
	require.NoError(t, merr)

	svc := app.NewChatService(app.ChatServiceConfig{
		Reader: failingReader{err: err}, Clock: clock, Logger: slog.New(slog.DiscardHandler),
	})
	return port.NewAuthenticatedChatServer(port.NewChatHandler(svc), validator, fakeRevocations{}), minted.Token
}

func withToken(ctx context.Context, token string) context.Context {
	return metadata.NewIncomingContext(ctx, metadata.Pairs("authorization", "Bearer "+token))
}

// TestHandlersMapErrorsWithTheirRequestContext: a handler passes its own
// request context to errmap, so the same downstream error is the caller's
// cancellation when the request was cancelled, and a server error when it was
// not (#70, D1 a with its condition).
func TestHandlersMapErrorsWithTheirRequestContext(t *testing.T) {
	downCanceled := status.Error(codes.Canceled, "firestore: context canceled")
	tests := []struct {
		name      string
		cancelReq bool
		err       error
		want      codes.Code
	}{
		{"cancelled request, downstream Canceled", true, downCanceled, codes.Canceled},
		{"live request, downstream Canceled", false, downCanceled, codes.Internal},
		{"live request, Go DeadlineExceeded", false, fmt.Errorf("read: %w", context.DeadlineExceeded), codes.DeadlineExceeded},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			server, token := chain(t, tt.err)
			ctx, cancel := context.WithCancel(context.Background())
			if tt.cancelReq {
				cancel()
			} else {
				defer cancel()
			}

			_, err := server.ListChats(withToken(ctx, token), &messagingv1.ListChatsRequest{})

			assert.Equal(t, tt.want, status.Code(err))
		})
	}
}

// TestAuthRefusalUsesTheRequestContext: authenticate returns a nil context on
// a refusal, so the refusal must be mapped with the request's own context. A
// cancelled request without a token is still UNAUTHENTICATED, without a panic.
func TestAuthRefusalUsesTheRequestContext(t *testing.T) {
	server, _ := chain(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	cancel()

	_, err := server.ListChats(ctx, &messagingv1.ListChatsRequest{})

	assert.Equal(t, codes.Unauthenticated, status.Code(err))
}
