package port

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"sort"
	"strings"
	"testing"

	"github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	messagingv1 "github.com/aelexs/realtime-messaging-platform/gen/messaging/v1"
	"github.com/aelexs/realtime-messaging-platform/internal/domain"
	"github.com/aelexs/realtime-messaging-platform/internal/errmap"
	"github.com/aelexs/realtime-messaging-platform/internal/requestid"
)

// failingChatServer answers GetChat with err, converted the way every port
// handler converts a domain error (errmap.ToGRPCError).
type failingChatServer struct {
	messagingv1.UnimplementedChatMgmtServiceServer
	err error
}

func (s *failingChatServer) GetChat(
	ctx context.Context, _ *messagingv1.GetChatRequest,
) (*messagingv1.GetChatResponse, error) {
	return nil, errmap.ToGRPCError(ctx, s.err)
}

// serveError runs GET /v1/chats/c1 through a mux built with
// ServeMuxOptions, so the test exercises what the service installs.
func serveError(t *testing.T, err error) *httptest.ResponseRecorder {
	t.Helper()

	mux := runtime.NewServeMux(ServeMuxOptions()...)
	require.NoError(t, messagingv1.RegisterChatMgmtServiceHandlerServer(
		context.Background(), mux, &failingChatServer{err: err}))

	req := httptest.NewRequestWithContext(context.Background(), http.MethodGet, "/v1/chats/c1", strings.NewReader(""))
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, req)
	return rec
}

// defaultBody is what grpc-gateway's own error handler writes for err, with
// the service's marshaler and no error handler of ours: the status and content
// type the envelope keeps.
func defaultBody(t *testing.T, err error) *httptest.ResponseRecorder {
	t.Helper()

	mux := runtime.NewServeMux(ServeMuxOptions()...)
	req := httptest.NewRequestWithContext(context.Background(), http.MethodGet, "/v1/chats/c1", nil)
	_, marshaler := runtime.MarshalerForRequest(mux, req)
	rec := httptest.NewRecorder()
	runtime.DefaultHTTPErrorHandler(context.Background(), mux, marshaler, rec, req,
		errmap.ToGRPCError(context.Background(), err))
	return rec
}

// TestRESTErrorBody is T5 of #44 (#77): the REST error body is exactly
// ADR-006 §1.5's envelope, {"error": {code, message, request_id}}. grpc-gateway's
// top-level code, message and details are gone (the contract step; deprecated
// since ADR-006 v1.4). The HTTP status and content type stay grpc-gateway's.
func TestRESTErrorBody(t *testing.T) {
	t.Run("envelope_only", func(t *testing.T) {
		for _, tc := range []struct {
			name       string
			err        error
			status     int
			code, desc string
		}{
			// The 403 pair the numeric code could not tell apart (#44 context E6).
			{"not member", domain.ErrNotMember, http.StatusForbidden, "NOT_MEMBER", domain.ErrNotMember.Error()},
			{"forbidden", domain.ErrForbidden, http.StatusForbidden, "PERMISSION_DENIED", domain.ErrForbidden.Error()},
			{"already member", domain.ErrAlreadyMember, http.StatusConflict, "ALREADY_A_MEMBER", domain.ErrAlreadyMember.Error()},
			{"unauthenticated", domain.ErrUnauthorized, http.StatusUnauthorized, "UNAUTHENTICATED", domain.ErrUnauthorized.Error()},
			// Not a domain error: the code and message never carry its detail.
			{"internal", assert.AnError, http.StatusInternalServerError, "INTERNAL", "internal error"},
		} {
			t.Run(tc.name, func(t *testing.T) {
				rec := serveError(t, tc.err)
				def := defaultBody(t, tc.err)

				assert.Equal(t, tc.status, rec.Code)
				assert.Equal(t, def.Code, rec.Code, "the HTTP status is grpc-gateway's")
				assert.Equal(t, def.Header().Get("Content-Type"), rec.Header().Get("Content-Type"))

				var body map[string]json.RawMessage
				require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &body), rec.Body.String())
				assert.Equal(t, []string{"error"}, keys(body), "the body is exactly the envelope: %s", rec.Body.String())

				var envelope map[string]any
				require.NoError(t, json.Unmarshal(body["error"], &envelope))
				assert.Equal(t, tc.code, envelope["code"])
				assert.Equal(t, tc.desc, envelope["message"])
				assert.Len(t, envelope, 2, "error carries code and message; request_id only when the request has one (#78)")
			})
		}
	})

	t.Run("request_id", func(t *testing.T) {
		// #78 D4: error carries the request's ID, the one the HTTP middleware
		// put in the context and echoed in X-Request-ID.
		const id = "550e8400-e29b-41d4-a716-446655440000"
		mux := runtime.NewServeMux(ServeMuxOptions()...)
		require.NoError(t, messagingv1.RegisterChatMgmtServiceHandlerServer(
			context.Background(), mux, &failingChatServer{err: domain.ErrNotMember}))
		req := httptest.NewRequestWithContext(requestid.NewContext(context.Background(), id),
			http.MethodGet, "/v1/chats/c1", nil)
		rec := httptest.NewRecorder()
		mux.ServeHTTP(rec, req)

		var body map[string]json.RawMessage
		require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &body), rec.Body.String())
		assert.Equal(t, []string{"error"}, keys(body), rec.Body.String())
		var envelope map[string]string
		require.NoError(t, json.Unmarshal(body["error"], &envelope))
		assert.Equal(t, map[string]string{
			"code": "NOT_MEMBER", "message": domain.ErrNotMember.Error(), "request_id": id,
		}, envelope)
	})

	t.Run("gateway_error", func(t *testing.T) {
		// An error grpc-gateway raises itself carries no domain error: its code
		// is the gRPC code's name.
		mux := runtime.NewServeMux(ServeMuxOptions()...)
		require.NoError(t, messagingv1.RegisterChatMgmtServiceHandlerServer(
			context.Background(), mux, &failingChatServer{}))
		req := httptest.NewRequestWithContext(context.Background(), http.MethodPost, "/v1/chats", strings.NewReader("{not json"))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		mux.ServeHTTP(rec, req)

		assert.Equal(t, http.StatusBadRequest, rec.Code)
		var body map[string]json.RawMessage
		require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &body), rec.Body.String())
		assert.Equal(t, []string{"error"}, keys(body), rec.Body.String())
		var envelope map[string]string
		require.NoError(t, json.Unmarshal(body["error"], &envelope))
		assert.Equal(t, "INVALID_ARGUMENT", envelope["code"])
	})
}

// keys is the body's top-level keys, sorted.
func keys(m map[string]json.RawMessage) []string {
	out := make([]string, 0, len(m))
	for k := range m {
		out = append(out, k)
	}
	sort.Strings(out)
	return out
}

// TestEnvelopeMarshalerWritesOnlyTheEnvelope: whatever the wrapped marshaler
// would write for grpc-gateway's status object, the body is the envelope alone
// (#77). Before #77 the marshaler merged `error` into that object and refused a
// non-object (K1); it no longer reads the object, so there is nothing to refuse.
func TestEnvelopeMarshalerWritesOnlyTheEnvelope(t *testing.T) {
	for _, raw := range []string{`{"code":7,"message":"m","details":[]}`, `null`, `[1]`, `{not json`} {
		m := envelopeMarshaler{Marshaler: rawMarshaler(raw), env: restError{Code: "NOT_MEMBER", Message: "m"}}

		buf, err := m.Marshal(nil)

		require.NoError(t, err, "wrapped body %s", raw)
		assert.JSONEq(t, `{"error":{"code":"NOT_MEMBER","message":"m"}}`, string(buf), "wrapped body %s", raw)
	}
}

// rawMarshaler returns its bytes for any value.
type rawMarshaler string

func (r rawMarshaler) Marshal(any) ([]byte, error)        { return []byte(r), nil }
func (rawMarshaler) Unmarshal([]byte, any) error          { return nil }
func (rawMarshaler) NewDecoder(io.Reader) runtime.Decoder { return nil }
func (rawMarshaler) NewEncoder(io.Writer) runtime.Encoder { return nil }
func (rawMarshaler) ContentType(any) string               { return "application/json" }
