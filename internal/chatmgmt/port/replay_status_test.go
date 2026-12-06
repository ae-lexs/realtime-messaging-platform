package port

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"google.golang.org/grpc"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/metadata"
	"google.golang.org/grpc/status"

	messagingv1 "github.com/aelexs/realtime-messaging-platform/gen/messaging/v1"
)

// replayServer answers CreateChat, AddMember and GetChat the way the real
// handler does at the gRPC boundary: a replay is announced with the
// x-idempotent-replay response metadata (Alexis's decision D2 on #40), and a
// replay whose resource is gone is NOT_FOUND carrying the same metadata
// (ADR-006 §10.4, replay against changed state).
type replayServer struct {
	messagingv1.UnimplementedChatMgmtServiceServer

	replay bool
	gone   bool
}

func (s *replayServer) announce(ctx context.Context) {
	if s.replay {
		_ = grpc.SetHeader(ctx, metadata.Pairs("x-idempotent-replay", "true"))
	}
}

func (s *replayServer) CreateChat(
	ctx context.Context, _ *messagingv1.CreateChatRequest,
) (*messagingv1.CreateChatResponse, error) {
	s.announce(ctx)
	if s.gone {
		return nil, status.Error(codes.NotFound, "chat no longer exists")
	}
	return &messagingv1.CreateChatResponse{Chat: &messagingv1.Chat{ChatId: "c1"}}, nil
}

func (s *replayServer) AddMember(
	ctx context.Context, _ *messagingv1.AddMemberRequest,
) (*messagingv1.AddMemberResponse, error) {
	s.announce(ctx)
	if s.gone {
		return nil, status.Error(codes.NotFound, "member no longer in chat")
	}
	return &messagingv1.AddMemberResponse{AddedBy: "u1"}, nil
}

func (s *replayServer) GetChat(
	_ context.Context, _ *messagingv1.GetChatRequest,
) (*messagingv1.GetChatResponse, error) {
	return &messagingv1.GetChatResponse{Chat: &messagingv1.Chat{ChatId: "c1"}}, nil
}

// serve runs one request through a mux built with ServeMuxOptions, so the
// test exercises the options the service installs.
func serve(t *testing.T, srv *replayServer, method, path string) *httptest.ResponseRecorder {
	t.Helper()

	mux := runtime.NewServeMux(ServeMuxOptions(false)...)
	require.NoError(t, messagingv1.RegisterChatMgmtServiceHandlerServer(context.Background(), mux, srv))

	var body *strings.Reader
	if method == http.MethodPost {
		body = strings.NewReader(`{}`)
	} else {
		body = strings.NewReader("")
	}
	req := httptest.NewRequestWithContext(context.Background(), method, path, body)
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, req)
	return rec
}

// TestFirstCreationAnswers201 is half of M1.4's prediction P3 and gate item 5:
// ADR-006 §4.1 and §4.5 answer a first creation with 201 Created, and today the
// bridge answers every success with 200.
func TestFirstCreationAnswers201(t *testing.T) {
	for _, tc := range []struct{ name, path string }{
		{"CreateChat", "/v1/chats"},
		{"AddMember", "/v1/chats/c1/members"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			rec := serve(t, &replayServer{}, http.MethodPost, tc.path)

			assert.Equal(t, http.StatusCreated, rec.Code)
			assert.Empty(t, rec.Header().Get("X-Idempotent-Replay"))
		})
	}
}

// TestReplayAnswers200WithHeader is the other half of P3: a replay is 200 OK
// with X-Idempotent-Replay: true (ADR-006 §10.3), whether it came from the key
// or, for a direct chat, the sentinel (§10.5).
func TestReplayAnswers200WithHeader(t *testing.T) {
	for _, tc := range []struct{ name, path string }{
		{"CreateChat", "/v1/chats"},
		{"AddMember", "/v1/chats/c1/members"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			rec := serve(t, &replayServer{replay: true}, http.MethodPost, tc.path)

			assert.Equal(t, http.StatusOK, rec.Code)
			assert.Equal(t, "true", rec.Header().Get("X-Idempotent-Replay"))
			assert.Empty(t, rec.Header().Get("Grpc-Metadata-X-Idempotent-Replay"),
				"the replay header is exposed under its own name, not the default Grpc-Metadata- prefix")
		})
	}
}

// TestReplayOfAGoneResourceIs404WithHeader covers ADR-006 §10.4's replay
// against changed state: 404 NOT_FOUND, still marked as a replay.
func TestReplayOfAGoneResourceIs404WithHeader(t *testing.T) {
	rec := serve(t, &replayServer{replay: true, gone: true}, http.MethodPost, "/v1/chats/c1/members")

	assert.Equal(t, http.StatusNotFound, rec.Code)
	assert.Equal(t, "true", rec.Header().Get("X-Idempotent-Replay"))
}

// TestOtherReadsKeep200 keeps the 201 mapping from leaking: only the two
// creating methods answer 201 (ADR-006 §10.1; D3 ignores the key elsewhere).
func TestOtherReadsKeep200(t *testing.T) {
	rec := serve(t, &replayServer{}, http.MethodGet, "/v1/chats/c1")

	assert.Equal(t, http.StatusOK, rec.Code)
}
