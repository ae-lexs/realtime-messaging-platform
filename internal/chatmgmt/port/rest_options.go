package port

import (
	"github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
	"google.golang.org/protobuf/encoding/protojson"
)

// ServeMuxOptions returns the grpc-gateway configuration the REST bridge needs.
//
// Both options correct a default whose failure mode is silence — the response
// or the request looks fine and simply lacks something.
//
// restErrorEnvelope is CHATMGMT_REST_ERROR_ENVELOPE (#44 T2, D5 a): on, a REST
// error body also carries ADR-006 §1.5's `error` object (rest_error.go).
func ServeMuxOptions(restErrorEnvelope bool) []runtime.ServeMuxOption {
	return []runtime.ServeMuxOption{
		runtime.WithErrorHandler(restErrorHandler(restErrorEnvelope)),
		runtime.WithIncomingHeaderMatcher(IncomingHeaderMatcher),
		// A replay's x-idempotent-replay metadata becomes X-Idempotent-Replay,
		// not Grpc-Metadata-X-Idempotent-Replay, on success and error
		// responses alike (ADR-006 §10.3, §10.4).
		runtime.WithOutgoingHeaderMatcher(OutgoingHeaderMatcher),
		// First creations answer 201; replays keep 200 (ADR-006 §4.1, §10.3).
		runtime.WithForwardResponseOption(createdOnFirstCreation),
		// REST requests carry their RPC name as rpc.method on
		// http.server.request.duration (ADR-012 v1.2 §1.3; rpc_method_label.go).
		runtime.WithMetadata(labelRPCMethod),
		runtime.WithMarshalerOption(runtime.MIMEWildcard, &runtime.JSONPb{
			MarshalOptions: protojson.MarshalOptions{
				// protojson omits zero values by default, so a bool that is
				// false is not rendered as `false` — it is absent. The live
				// gate caught it on VerifyOTP: a returning user's response
				// carried no is_new_user at all, leaving a client to infer
				// "false" from "missing" and unable to tell that apart from a
				// field the server never set. Emitting unpopulated fields makes
				// the JSON match the proto: every field the message declares is
				// present with its value.
				EmitUnpopulated: true,
			},
			UnmarshalOptions: protojson.UnmarshalOptions{
				// A request naming a field this build does not know is a
				// version skew, not a malformed request. Rejecting it would
				// make adding an optional field a breaking change for older
				// servers.
				DiscardUnknown: true,
			},
		}),
	}
}
