package server

import (
	"net/http"

	"go.opentelemetry.io/contrib/instrumentation/google.golang.org/grpc/otelgrpc"
	"go.opentelemetry.io/contrib/instrumentation/net/http/otelhttp"
	"go.opentelemetry.io/otel/metric"
	"go.opentelemetry.io/otel/propagation"
	"go.opentelemetry.io/otel/trace/noop"
	"google.golang.org/grpc"
)

// Golden-signal instrumentation (ADR-012 v1.1 §1.3): the instrumentation
// libraries record request duration, and with it traffic and errors, under
// their semantic-convention names. A service with a gRPC port gets
// rpc.server.call.duration; every service's HTTP mux, REST included, gets
// http.server.request.duration.
//
// Metrics only. The libraries' spans and trace-context propagation are turned
// off: the services already create their own spans, and a library root span
// per request would change every trace tree (and the documented `root:` trace
// queries). Turning them on is a separate decision.

// grpcServerOptions returns the gRPC server options that record
// rpc.server.call.duration (by rpc.method and rpc.response.status_code) into mp.
func grpcServerOptions(mp metric.MeterProvider) []grpc.ServerOption {
	return []grpc.ServerOption{
		grpc.StatsHandler(otelgrpc.NewServerHandler(
			otelgrpc.WithMeterProvider(mp),
			otelgrpc.WithTracerProvider(noop.NewTracerProvider()),
			otelgrpc.WithPropagators(propagation.NewCompositeTextMapPropagator()),
		)),
	}
}

// httpHandler is every service's HTTP handler chain: the request ID outermost
// (ADR-006 §1.4, #78), so every response carries X-Request-ID, then the
// request metrics.
func httpHandler(h http.Handler, mp metric.MeterProvider, serverName string) http.Handler {
	return withRequestID(instrumentHTTP(h, mp, serverName))
}

// instrumentHTTP wraps the service's HTTP mux so every request except the
// /healthz probe records http.server.request.duration into mp. Probes are
// excluded because they are the kubelet's polling, not traffic.
//
// serverName ("host:port") sets server.address and server.port. Without it,
// otelhttp takes both from the request's Host header, which any client
// chooses, and an internet-facing service would grow a series per value.
func instrumentHTTP(h http.Handler, mp metric.MeterProvider, serverName string) http.Handler {
	return otelhttp.NewHandler(h, "http.server",
		otelhttp.WithMeterProvider(mp),
		otelhttp.WithServerName(serverName),
		otelhttp.WithTracerProvider(noop.NewTracerProvider()),
		otelhttp.WithPropagators(propagation.NewCompositeTextMapPropagator()),
		otelhttp.WithFilter(func(r *http.Request) bool { return r.URL.Path != "/healthz" }),
	)
}
