package server

import (
	"net/http"
	"strings"

	"github.com/google/uuid"

	"github.com/aelexs/realtime-messaging-platform/internal/requestid"
)

// canonicalUUIDLen is the length of a UUID in its canonical form,
// xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx.
const canonicalUUIDLen = 36

// withRequestID gives every request an ID (ADR-006 §1.4, #78): the client's
// X-Request-ID when it is a UUID in canonical form (lower-cased), otherwise a
// new UUIDv4. The ID is set as the X-Request-ID response header before h runs,
// so it is on every response h writes, errors included, and put in the request
// context (requestid.FromContext) for any layer that reports it.
//
// A client value that is not a canonical UUID is replaced, never echoed
// (#78 D2): echoing it would put client-chosen bytes into response headers and
// anything that later logs the ID.
func withRequestID(h http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		id := clientRequestID(r.Header.Get(requestid.Header))
		if id == "" {
			id = uuid.NewString()
		}
		w.Header().Set(requestid.Header, id)
		h.ServeHTTP(w, r.WithContext(requestid.NewContext(r.Context(), id)))
	})
}

// clientRequestID returns v lower-cased when it is a UUID in canonical form,
// and "" for anything else. uuid.Parse alone also accepts the braced, urn: and
// dash-less forms, so the length is checked first.
func clientRequestID(v string) string {
	if len(v) != canonicalUUIDLen {
		return ""
	}
	if _, err := uuid.Parse(v); err != nil {
		return ""
	}
	return strings.ToLower(v)
}
