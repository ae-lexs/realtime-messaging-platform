package port

import (
	"context"
	"net/http"
	"strings"

	"github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
	"go.opentelemetry.io/contrib/instrumentation/net/http/otelhttp"
	semconv "go.opentelemetry.io/otel/semconv/v1.43.0"
	"google.golang.org/grpc/metadata"
)

// labelRPCMethod adds the RPC a REST request dispatches to, as rpc.method, to
// the request's http.server.request.duration (ADR-012 v1.2 §1.3).
//
// Why it is needed: at the HTTP mux, otelhttp reports http.route="/v1/" for
// every REST call, so REST traffic has no per-endpoint key. The value uses the
// format otelgrpc gives rpc.method on the gRPC port (package.Service/Method),
// so one query shape groups both.
//
// Why a metadata annotator and not a runtime.Middleware: a middleware runs
// before the generated handler annotates the context with the RPC name, so it
// cannot read it. The gateway calls metadata annotators from
// AnnotateIncomingContext, right after it sets that name. The annotator adds no
// metadata: it returns nil.
func labelRPCMethod(ctx context.Context, _ *http.Request) metadata.MD {
	method, ok := runtime.RPCMethod(ctx)
	if !ok {
		return nil
	}
	if labeler, found := otelhttp.LabelerFromContext(ctx); found {
		labeler.Add(semconv.RPCMethod(strings.TrimPrefix(method, "/")))
	}
	return nil
}
