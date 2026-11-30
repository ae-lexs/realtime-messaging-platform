# Golden-signals dashboard for one service (#60; ADR-012 §5.4): traffic,
# server-fault and client errors, latency p50/p95/p99 over successful requests,
# p95 of failed requests, and CPU/memory saturation against requests.
#
# Every dataset is PromQL (timeSeriesQuery.prometheusQuery), so the panels carry
# over to Grafana unchanged (#48 D1 a). The dashboard is a JSON template, not
# HCL, so scripts/dashboard-check.sh can test the real file offline: PromQL
# only, and dotted names selected with {__name__="..."}. Managed Prometheus
# stores OpenTelemetry names and label keys with their dots and refuses a regex
# on __name__ (live read, 2026-11-30), so the template quotes both.
#
# Error and latency definitions are Alexis's (#60, 2026-11-30): D1 a (errors are
# server faults; client errors in their own tile), D3 c (latency over successful
# requests, plus a p95 tile for failed ones).
resource "google_monitoring_dashboard" "golden_signals" {
  project = var.project_id

  dashboard_json = templatefile("${path.module}/golden-signals.json.tftpl", {
    display_name = "${var.name_prefix} ${var.job} golden signals"
    job          = var.job
    namespace    = var.namespace
    rate_window  = var.rate_window
  })
}
