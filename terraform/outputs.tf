output "dashboard_url" {
  description = "SLO dashboard."
  value       = "${var.grafana_url}/d/${local.dashboard_uid}"
}
