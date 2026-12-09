package server

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/google/uuid"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"go.opentelemetry.io/otel/metric/noop"

	"github.com/aelexs/realtime-messaging-platform/internal/requestid"
)

// TestRequestID is #78's D1 and D2: every HTTP response carries X-Request-ID
// (ADR-006 §1.4). A client value is echoed only when it is a canonical UUID;
// anything else is replaced by a new UUIDv4, never echoed. The handler sees
// the same ID in its request context.
func TestRequestID(t *testing.T) {
	const clientID = "550e8400-e29b-41d4-a716-446655440000"

	serve := func(t *testing.T, header *string, status int) (*httptest.ResponseRecorder, string) {
		t.Helper()
		var seen string
		h := withRequestID(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			seen, _ = requestid.FromContext(r.Context())
			w.WriteHeader(status)
		}))
		req := httptest.NewRequestWithContext(context.Background(), http.MethodGet, "/v1/chats", nil)
		if header != nil {
			req.Header.Set(requestid.Header, *header)
		}
		rec := httptest.NewRecorder()
		h.ServeHTTP(rec, req)
		return rec, seen
	}

	assertGenerated := func(t *testing.T, rec *httptest.ResponseRecorder, seen, notEqual string) {
		t.Helper()
		got := rec.Header().Get(requestid.Header)
		require.NotEmpty(t, got, "the response carries X-Request-ID")
		parsed, err := uuid.Parse(got)
		require.NoError(t, err)
		assert.Equal(t, uuid.Version(4), parsed.Version())
		assert.Equal(t, parsed.String(), got, "canonical lower-case form")
		assert.NotEqual(t, notEqual, got)
		assert.Equal(t, got, seen, "the handler's context holds the header's ID")
	}

	t.Run("generated when absent", func(t *testing.T) {
		rec, seen := serve(t, nil, http.StatusOK)
		assertGenerated(t, rec, seen, "")
	})

	t.Run("a new ID per request", func(t *testing.T) {
		a, _ := serve(t, nil, http.StatusOK)
		b, _ := serve(t, nil, http.StatusOK)
		assert.NotEqual(t, a.Header().Get(requestid.Header), b.Header().Get(requestid.Header))
	})

	t.Run("a canonical UUID is echoed", func(t *testing.T) {
		v := clientID
		rec, seen := serve(t, &v, http.StatusOK)
		assert.Equal(t, clientID, rec.Header().Get(requestid.Header))
		assert.Equal(t, clientID, seen)
	})

	t.Run("an upper-case UUID is echoed lower-cased", func(t *testing.T) {
		v := strings.ToUpper(clientID)
		rec, _ := serve(t, &v, http.StatusOK)
		assert.Equal(t, clientID, rec.Header().Get(requestid.Header))
	})

	for name, v := range map[string]string{
		"empty":               "",
		"not a UUID":          "abc\r\nSet-Cookie: x=1",
		"braced UUID":         "{" + clientID + "}",
		"urn UUID":            "urn:uuid:" + clientID,
		"too long":            clientID + clientID,
		"uuid without dashes": strings.ReplaceAll(clientID, "-", ""),
	} {
		t.Run("replaced: "+name, func(t *testing.T) {
			rec, seen := serve(t, &v, http.StatusOK)
			assertGenerated(t, rec, seen, v)
		})
	}

	// Values of exactly the canonical length that are not UUIDs (#78 review
	// attempt 1, F1). The cases above are all stopped by the length check;
	// these pass it, so only the uuid.Parse check can replace them. The length
	// is asserted so a case that drifts off 36 characters fails here instead of
	// silently testing the length check again.
	for name, v := range map[string]string{
		"36 chars, not hex":              "zzzzzzzz-zzzz-zzzz-zzzz-zzzzzzzzzzzz",
		"36 chars, dashes misplaced":     "550e8400e-29b-41d4-a716-446655440000",
		"36 chars, header-hostile bytes": "550e8400-e29b-41d4-a716-4466554;x, 0",
	} {
		t.Run("replaced: "+name, func(t *testing.T) {
			require.Len(t, v, canonicalUUIDLen, "the case must pass the length check to reach uuid.Parse")
			rec, seen := serve(t, &v, http.StatusOK)
			assertGenerated(t, rec, seen, v)
		})
	}

	t.Run("on an error response", func(t *testing.T) {
		rec, seen := serve(t, nil, http.StatusInternalServerError)
		assertGenerated(t, rec, seen, "")
	})

	t.Run("on the service's handler chain, /healthz included", func(t *testing.T) {
		mux := http.NewServeMux()
		mux.HandleFunc("/healthz", func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusOK) })
		h := httpHandler(mux, noop.NewMeterProvider(), "localhost:8083")
		rec := httptest.NewRecorder()
		h.ServeHTTP(rec, httptest.NewRequestWithContext(context.Background(), http.MethodGet, "/healthz", nil))
		assert.NotEmpty(t, rec.Header().Get(requestid.Header))
	})
}
