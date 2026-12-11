package port

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"

	"github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
	"google.golang.org/genproto/googleapis/rpc/code"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/status"

	"github.com/aelexs/realtime-messaging-platform/internal/errmap"
	"github.com/aelexs/realtime-messaging-platform/internal/requestid"
)

// restErrorHandler writes REST error bodies as ADR-006 §1.5's envelope,
// {"error": {code, message, request_id}}, and nothing else (#44 T5, #77): the
// top-level code, message and details grpc-gateway writes by default are gone
// (deprecated since ADR-006 v1.4). `code` is the string code from
// errmap.ToHTTPError, so a client can tell NOT_MEMBER from PERMISSION_DENIED,
// which the numeric gRPC code 7 never could. The HTTP status, headers and
// trailers are grpc-gateway's: only the marshaled body is ours.
func restErrorHandler() runtime.ErrorHandlerFunc {
	return func(ctx context.Context, mux *runtime.ServeMux, marshaler runtime.Marshaler,
		w http.ResponseWriter, r *http.Request, err error,
	) {
		env := envelopeFor(err)
		// The ID the HTTP middleware assigned and echoed in X-Request-ID
		// (internal/server, #78); ctx derives from the request context. Absent
		// only when the mux runs without the middleware.
		env.RequestID, _ = requestid.FromContext(ctx)
		runtime.DefaultHTTPErrorHandler(ctx, mux, envelopeMarshaler{Marshaler: marshaler, env: env}, w, r, err)
	}
}

// restError is ADR-006 §1.5's `error` object: code and message (#44 D4 a) and
// the request ID (#78 D4); no details yet.
type restError struct {
	Code      string `json:"code"`
	Message   string `json:"message"`
	RequestID string `json:"request_id,omitempty"`
}

// envelopeFor names err. A domain error that errmap mapped (it unwraps from
// errmap.ToGRPCError's result) takes ToHTTPError's code; anything else, such as
// a malformed body grpc-gateway rejects itself or a status decided by the
// request context, takes the gRPC code's canonical name. The message is the
// status message the default body already carries, never more detail.
func envelopeFor(err error) restError {
	s := status.Convert(err)
	name := "UNKNOWN"
	if c := s.Code(); c <= codes.Unauthenticated { // the last canonical code
		name = code.Code_name[int32(c)]
	}
	if mapped := errmap.ToHTTPError(err); mapped.Code != "INTERNAL" {
		name = mapped.Code
	}
	return restError{Code: name, Message: s.Message()}
}

// envelopeMarshaler writes the envelope in place of the status object
// grpc-gateway hands it; every other method is the wrapped marshaler's, so the
// content type is unchanged.
type envelopeMarshaler struct {
	runtime.Marshaler
	env restError
}

// envelope is the whole REST error body (ADR-006 §1.5).
type envelope struct {
	Error restError `json:"error"`
}

// Marshal writes {"error": ...} and ignores v, grpc-gateway's status object:
// nothing of it reaches the wire except through env.
func (m envelopeMarshaler) Marshal(any) ([]byte, error) {
	buf, err := json.Marshal(envelope{Error: m.env})
	if err != nil {
		return nil, fmt.Errorf("rest error envelope: %w", err)
	}
	return buf, nil
}
