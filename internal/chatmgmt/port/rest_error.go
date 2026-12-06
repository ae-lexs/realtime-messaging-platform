package port

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"

	"github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
	"google.golang.org/genproto/googleapis/rpc/code"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/status"

	"github.com/aelexs/realtime-messaging-platform/internal/errmap"
	"github.com/aelexs/realtime-messaging-platform/internal/requestid"
)

// restErrorHandler writes REST error bodies (#44 T2, ADR-006 §1.5).
//
// Off (CHATMGMT_REST_ERROR_ENVELOPE unset or false), it is grpc-gateway's own
// handler: the body is {"code": <gRPC code>, "message", "details"}, byte for
// byte as before. On, the body keeps those keys and adds an `error` object
// {code, message} (D4 a, expand): `code` is the string code from
// errmap.ToHTTPError, so a client can tell NOT_MEMBER from PERMISSION_DENIED,
// which the numeric code 7 never could. The HTTP status, headers and trailers
// are grpc-gateway's either way: only the marshaled body differs.
func restErrorHandler(envelope bool) runtime.ErrorHandlerFunc {
	if !envelope {
		return runtime.DefaultHTTPErrorHandler
	}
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

// restError is ADR-006 §1.5's `error` object as the expand step writes it:
// code and message (D4 a) and the request ID (#78 D4); no details yet.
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

// envelopeMarshaler adds `error` to the JSON object its Marshaler writes for
// the error status; every other method is the wrapped marshaler's.
type envelopeMarshaler struct {
	runtime.Marshaler
	env restError
}

// Marshal writes the wrapped marshaler's object plus the `error` key. A body
// that is not a JSON object is an error, never a silent copy without the key:
// grpc-gateway then answers 500 with its fallback body and logs it.
func (m envelopeMarshaler) Marshal(v any) ([]byte, error) {
	buf, err := m.Marshaler.Marshal(v)
	if err != nil {
		return nil, err
	}
	var body map[string]json.RawMessage
	if uerr := json.Unmarshal(buf, &body); uerr != nil {
		return nil, fmt.Errorf("rest error envelope: the error body is not a JSON object: %w", uerr)
	}
	if body == nil {
		return nil, errors.New("rest error envelope: the error body is JSON null, not an object")
	}
	env, merr := json.Marshal(m.env)
	if merr != nil {
		return nil, fmt.Errorf("rest error envelope: %w", merr)
	}
	body["error"] = env
	return json.Marshal(body)
}
