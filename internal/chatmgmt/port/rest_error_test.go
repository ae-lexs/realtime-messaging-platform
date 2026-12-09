package port

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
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
// ServeMuxOptions(envelope), so the test exercises what the service installs.
func serveError(t *testing.T, envelope bool, err error) *httptest.ResponseRecorder {
	t.Helper()

	mux := runtime.NewServeMux(ServeMuxOptions(envelope)...)
	require.NoError(t, messagingv1.RegisterChatMgmtServiceHandlerServer(
		context.Background(), mux, &failingChatServer{err: err}))

	req := httptest.NewRequestWithContext(context.Background(), http.MethodGet, "/v1/chats/c1", strings.NewReader(""))
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, req)
	return rec
}

// defaultBody is what grpc-gateway's own error handler writes for err, with
// the service's marshaler and no error handler of ours: the flag-off contract.
func defaultBody(t *testing.T, err error) *httptest.ResponseRecorder {
	t.Helper()

	mux := runtime.NewServeMux(ServeMuxOptions(false)...)
	req := httptest.NewRequestWithContext(context.Background(), http.MethodGet, "/v1/chats/c1", nil)
	_, marshaler := runtime.MarshalerForRequest(mux, req)
	rec := httptest.NewRecorder()
	runtime.DefaultHTTPErrorHandler(context.Background(), mux, marshaler, rec, req,
		errmap.ToGRPCError(context.Background(), err))
	return rec
}

// TestRESTErrorBody is T2 of #44 (#74): behind CHATMGMT_REST_ERROR_ENVELOPE the
// REST error body keeps grpc-gateway's keys and adds ADR-006 §1.5's `error`
// object {code, message}, the code from errmap.ToHTTPError (D4 a). Off, it is
// grpc-gateway's default body, byte for byte.
func TestRESTErrorBody(t *testing.T) {
	t.Run("flag_off", func(t *testing.T) {
		for _, err := range []error{domain.ErrNotMember, domain.ErrForbidden, domain.ErrUnauthorized, assert.AnError} {
			rec := serveError(t, false, err)
			want := defaultBody(t, err)

			assert.Equal(t, want.Code, rec.Code, "status for %v", err)
			assert.Equal(t, want.Body.String(), rec.Body.String(), "body for %v", err)
			assert.NotContains(t, rec.Body.String(), `"error"`)
		}
	})

	t.Run("flag_on", func(t *testing.T) {
		for _, tc := range []struct {
			name       string
			err        error
			status     int
			grpcCode   float64
			code, desc string
		}{
			// The 403 pair the wire could not tell apart (#44 context E6).
			{"not member", domain.ErrNotMember, http.StatusForbidden, 7, "NOT_MEMBER", domain.ErrNotMember.Error()},
			{"forbidden", domain.ErrForbidden, http.StatusForbidden, 7, "PERMISSION_DENIED", domain.ErrForbidden.Error()},
			{"already member", domain.ErrAlreadyMember, http.StatusConflict, 6, "ALREADY_A_MEMBER", domain.ErrAlreadyMember.Error()},
			// Not a domain error: the code and message never carry its detail.
			{"internal", assert.AnError, http.StatusInternalServerError, 13, "INTERNAL", "internal error"},
		} {
			t.Run(tc.name, func(t *testing.T) {
				rec := serveError(t, true, tc.err)
				off := serveError(t, false, tc.err)

				assert.Equal(t, tc.status, rec.Code, "the HTTP status is unchanged by the flag")
				assert.Equal(t, off.Code, rec.Code)
				assert.Equal(t, off.Header().Get("Content-Type"), rec.Header().Get("Content-Type"))

				var body map[string]any
				require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &body), rec.Body.String())

				// The old keys stay, with the values the flag-off body has.
				var old map[string]any
				require.NoError(t, json.Unmarshal(off.Body.Bytes(), &old))
				for k, v := range old {
					assert.Equal(t, v, body[k], "top-level key %q", k)
				}
				assert.Equal(t, tc.grpcCode, body["code"])

				envelope, ok := body["error"].(map[string]any)
				require.True(t, ok, "body has an error object: %s", rec.Body.String())
				assert.Equal(t, tc.code, envelope["code"])
				assert.Equal(t, tc.desc, envelope["message"])
				assert.Len(t, envelope, 2, "error carries code and message; request_id only when the request has one (#78)")
			})
		}
	})

	t.Run("flag_on_request_id", func(t *testing.T) {
		// #78 D4: with the flag on, error carries the request's ID, the one the
		// HTTP middleware put in the context and echoed in X-Request-ID.
		const id = "550e8400-e29b-41d4-a716-446655440000"
		mux := runtime.NewServeMux(ServeMuxOptions(true)...)
		require.NoError(t, messagingv1.RegisterChatMgmtServiceHandlerServer(
			context.Background(), mux, &failingChatServer{err: domain.ErrNotMember}))
		req := httptest.NewRequestWithContext(requestid.NewContext(context.Background(), id),
			http.MethodGet, "/v1/chats/c1", nil)
		rec := httptest.NewRecorder()
		mux.ServeHTTP(rec, req)

		var body struct {
			Error map[string]string `json:"error"`
		}
		require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &body), rec.Body.String())
		assert.Equal(t, "NOT_MEMBER", body.Error["code"])
		assert.Equal(t, id, body.Error["request_id"])
	})

	t.Run("flag_off_request_id", func(t *testing.T) {
		// Flag off stays grpc-gateway's body byte for byte, request ID or not.
		mux := runtime.NewServeMux(ServeMuxOptions(false)...)
		require.NoError(t, messagingv1.RegisterChatMgmtServiceHandlerServer(
			context.Background(), mux, &failingChatServer{err: domain.ErrNotMember}))
		req := httptest.NewRequestWithContext(requestid.NewContext(context.Background(), "550e8400-e29b-41d4-a716-446655440000"),
			http.MethodGet, "/v1/chats/c1", nil)
		rec := httptest.NewRecorder()
		mux.ServeHTTP(rec, req)

		assert.Equal(t, defaultBody(t, domain.ErrNotMember).Body.String(), rec.Body.String())
	})

	t.Run("flag_on_gateway_error", func(t *testing.T) {
		// An error grpc-gateway raises itself carries no domain error: its code
		// is the gRPC code's name.
		mux := runtime.NewServeMux(ServeMuxOptions(true)...)
		require.NoError(t, messagingv1.RegisterChatMgmtServiceHandlerServer(
			context.Background(), mux, &failingChatServer{}))
		req := httptest.NewRequestWithContext(context.Background(), http.MethodPost, "/v1/chats", strings.NewReader("{not json"))
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		mux.ServeHTTP(rec, req)

		assert.Equal(t, http.StatusBadRequest, rec.Code)
		var body struct {
			Code  float64           `json:"code"`
			Error map[string]string `json:"error"`
		}
		require.NoError(t, json.Unmarshal(rec.Body.Bytes(), &body), rec.Body.String())
		assert.Equal(t, float64(3), body.Code)
		assert.Equal(t, "INVALID_ARGUMENT", body.Error["code"])
	})
}

// TestEnvelopeMarshalerRefusesANonObject is K1: a body the marshaler cannot add
// `error` to is an error (grpc-gateway answers 500 and logs), never a body
// silently missing the key.
func TestEnvelopeMarshalerRefusesANonObject(t *testing.T) {
	for _, raw := range []string{`null`, `[1]`, `"x"`, `{not json`} {
		m := envelopeMarshaler{Marshaler: rawMarshaler(raw), env: restError{Code: "NOT_MEMBER"}}

		_, err := m.Marshal(nil)

		assert.Error(t, err, "body %s", raw)
	}
}

// rawMarshaler returns its bytes for any value.
type rawMarshaler string

func (r rawMarshaler) Marshal(any) ([]byte, error)        { return []byte(r), nil }
func (rawMarshaler) Unmarshal([]byte, any) error          { return nil }
func (rawMarshaler) NewDecoder(io.Reader) runtime.Decoder { return nil }
func (rawMarshaler) NewEncoder(io.Writer) runtime.Encoder { return nil }
func (rawMarshaler) ContentType(any) string               { return "application/json" }
