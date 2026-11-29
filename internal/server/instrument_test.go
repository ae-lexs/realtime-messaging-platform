package server

import (
	"context"
	"net"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"go.opentelemetry.io/otel/attribute"
	sdkmetric "go.opentelemetry.io/otel/sdk/metric"
	"go.opentelemetry.io/otel/sdk/metric/metricdata"
	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials/insecure"
	"google.golang.org/grpc/health"
	healthpb "google.golang.org/grpc/health/grpc_health_v1"
)

// The golden-signals dashboard (#60) queries these names and attributes. They
// come from the instrumentation libraries' defaults (ADR-012 v1.1 §1.3), so an
// upstream rename must fail here, not leave a panel empty.
const (
	grpcDurationMetric = "rpc.server.call.duration"
	httpDurationMetric = "http.server.request.duration"
)

func TestGRPCServerRecordsCallDurationByMethodAndStatus(t *testing.T) {
	// Arrange: a gRPC server built the way Run builds it, recording into an
	// in-memory reader, with the standard health service on a loopback port.
	reader := sdkmetric.NewManualReader()
	mp := sdkmetric.NewMeterProvider(sdkmetric.WithReader(reader))
	t.Cleanup(func() { _ = mp.Shutdown(context.Background()) })

	srv := grpc.NewServer(grpcServerOptions(mp)...)
	healthpb.RegisterHealthServer(srv, health.NewServer())
	ln, err := (&net.ListenConfig{}).Listen(context.Background(), "tcp", "127.0.0.1:0")
	require.NoError(t, err)
	go func() { _ = srv.Serve(ln) }()
	t.Cleanup(srv.Stop)

	conn, err := grpc.NewClient(ln.Addr().String(), grpc.WithTransportCredentials(insecure.NewCredentials()))
	require.NoError(t, err)
	t.Cleanup(func() { _ = conn.Close() })

	// Act
	_, err = healthpb.NewHealthClient(conn).Check(context.Background(), &healthpb.HealthCheckRequest{})
	require.NoError(t, err)

	// Assert
	points := histogramPoints(t, reader, grpcDurationMetric)
	require.Len(t, points, 1, "one call, one series")
	assertAttr(t, points[0].Attributes, "rpc.method", "grpc.health.v1.Health/Check")
	assertAttr(t, points[0].Attributes, "rpc.response.status_code", "OK")
	assert.Equal(t, uint64(1), points[0].Count)
}

func TestHTTPHandlerRecordsRequestDurationButNotHealthChecks(t *testing.T) {
	// Arrange: the mux Run serves, wrapped the way Run wraps it.
	reader := sdkmetric.NewManualReader()
	mp := sdkmetric.NewMeterProvider(sdkmetric.WithReader(reader))
	t.Cleanup(func() { _ = mp.Shutdown(context.Background()) })

	mux := http.NewServeMux()
	mux.HandleFunc("/healthz", func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusOK) })
	mux.HandleFunc("/v1/", func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusNotFound) })
	handler := instrumentHTTP(mux, mp, "testservice:8080")

	// Act: a probe and a REST request.
	for _, path := range []string{"/healthz", "/v1/chats"} {
		req := httptest.NewRequestWithContext(context.Background(), http.MethodGet, path, nil)
		handler.ServeHTTP(httptest.NewRecorder(), req)
	}

	// Assert: only the REST request is a series; kubelet probes are not traffic.
	points := histogramPoints(t, reader, httpDurationMetric)
	require.Len(t, points, 1, "the /healthz probe must not be recorded")
	assertAttr(t, points[0].Attributes, "http.request.method", "GET")
	assertIntAttr(t, points[0].Attributes, "http.response.status_code", http.StatusNotFound)
}

func histogramPoints(t *testing.T, reader sdkmetric.Reader, name string) []metricdata.HistogramDataPoint[float64] {
	t.Helper()
	var rm metricdata.ResourceMetrics
	require.NoError(t, reader.Collect(context.Background(), &rm))
	for _, sm := range rm.ScopeMetrics {
		for _, m := range sm.Metrics {
			if m.Name != name {
				continue
			}
			hist, ok := m.Data.(metricdata.Histogram[float64])
			require.True(t, ok, "%s is a float64 histogram", name)
			return hist.DataPoints
		}
	}
	t.Fatalf("no metric named %q was recorded", name)
	return nil
}

func assertAttr(t *testing.T, set attribute.Set, key, want string) {
	t.Helper()
	got, ok := set.Value(attribute.Key(key))
	if assert.True(t, ok, "attribute %s is missing", key) {
		assert.Equal(t, want, got.AsString(), "attribute %s", key)
	}
}

func assertIntAttr(t *testing.T, set attribute.Set, key string, want int) {
	t.Helper()
	got, ok := set.Value(attribute.Key(key))
	if assert.True(t, ok, "attribute %s is missing", key) {
		assert.Equal(t, int64(want), got.AsInt64(), "attribute %s", key)
	}
}

// TestHTTPServerAddressComesFromTheServiceNotTheClient guards cardinality: with
// no server name, otelhttp takes server.address and server.port from the
// request's Host header, which any client sets. An internet-facing service
// would then grow one series per Host value. The service names itself instead.
func TestHTTPServerAddressComesFromTheServiceNotTheClient(t *testing.T) {
	// Arrange
	reader := sdkmetric.NewManualReader()
	mp := sdkmetric.NewMeterProvider(sdkmetric.WithReader(reader))
	t.Cleanup(func() { _ = mp.Shutdown(context.Background()) })

	mux := http.NewServeMux()
	mux.HandleFunc("/v1/", func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusOK) })
	handler := instrumentHTTP(mux, mp, "gateway:8080")

	// Act: the same request with two client-chosen Host headers.
	for _, host := range []string{"evil.example:1234", "other.example"} {
		req := httptest.NewRequestWithContext(context.Background(), http.MethodGet, "/v1/chats", nil)
		req.Host = host
		handler.ServeHTTP(httptest.NewRecorder(), req)
	}

	// Assert: one series, named by the service.
	points := histogramPoints(t, reader, httpDurationMetric)
	require.Len(t, points, 1, "the Host header must not split series")
	assertAttr(t, points[0].Attributes, "server.address", "gateway")
	assertIntAttr(t, points[0].Attributes, "server.port", 8080)
	assert.Equal(t, uint64(2), points[0].Count)
}
