output "dashboard_id" {
  description = "The resource ID of the dashboard (projects/{number}/dashboards/{id})."
  value       = google_monitoring_dashboard.golden_signals.id
}
