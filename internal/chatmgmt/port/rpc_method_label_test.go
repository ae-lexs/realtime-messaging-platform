package port

import (
	"context"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"go.opentelemetry.io/contrib/instrumentation/net/http/otelhttp"
	"go.opentelemetry.io/otel/attribute"
	sdkmetric "go.opentelemetry.io/otel/sdk/metric"
	"go.opentelemetry.io/otel/sdk/metric/metricdata"
)

// TestRESTRequestsCarryTheRPCName pins the per-endpoint key the dashboard (#60)
// groups REST traffic by. At the HTTP mux, otelhttp reports http.route="/v1/"
// for every REST call, so the gateway adds the RPC name as rpc.method, in the
// format otelgrpc uses on the gRPC port (package.Service/Method). ADR-012 v1.2 §1.3.
func TestRESTRequestsCarryTheRPCName(t *testing.T) {
	// Arrange: the gateway mux the service installs, behind otelhttp, with a
	// handler that does what generated Register…HandlerServer code does first:
	// annotate the incoming context with the RPC it dispatches to.
	reader := sdkmetric.NewManualReader()
	mp := sdkmetric.NewMeterProvider(sdkmetric.WithReader(reader))
	t.Cleanup(func() { _ = mp.Shutdown(context.Background()) })

	mux := runtime.NewServeMux(ServeMuxOptions(false)...)
	require.NoError(t, mux.HandlePath(http.MethodGet, "/v1/chats", func(w http.ResponseWriter, r *http.Request, _ map[string]string) {
		_, err := runtime.AnnotateIncomingContext(r.Context(), mux, r, "/messaging.v1.ChatMgmtService/ListChats")
		require.NoError(t, err)
		w.WriteHeader(http.StatusOK)
	}))
	handler := otelhttp.NewHandler(mux, "chatmgmt", otelhttp.WithMeterProvider(mp))

	// Act
	req := httptest.NewRequestWithContext(context.Background(), http.MethodGet, "/v1/chats", nil)
	handler.ServeHTTP(httptest.NewRecorder(), req)

	// Assert
	var rm metricdata.ResourceMetrics
	require.NoError(t, reader.Collect(context.Background(), &rm))
	var points []metricdata.HistogramDataPoint[float64]
	for _, sm := range rm.ScopeMetrics {
		for _, m := range sm.Metrics {
			if hist, ok := m.Data.(metricdata.Histogram[float64]); ok && m.Name == "http.server.request.duration" {
				points = hist.DataPoints
			}
		}
	}
	require.Len(t, points, 1)
	got, ok := points[0].Attributes.Value(attribute.Key("rpc.method"))
	require.True(t, ok, "REST request has no rpc.method")
	assert.Equal(t, "messaging.v1.ChatMgmtService/ListChats", got.AsString())
}
