locals {
  dashboard_uid = "slo-overview"
}

resource "grafana_folder" "slo" {
  title = "SLO"
  uid   = "slo"
}

module "demo_shop" {
  source = "./modules/slo-burn-rate"

  service    = "demo-shop"
  slo_target = 99.9

  error_query = "sum(rate(http_requests_total{service=\"demo-shop\", code=~\"5..\"}[$window]))"
  total_query = "sum(rate(http_requests_total{service=\"demo-shop\"}[$window]))"

  datasource_uid = "prometheus"
  folder_uid     = grafana_folder.slo.uid
  runbook_url    = "${var.runbook_base_url}/error-budget-burn.md"

  annotations = {
    __dashboardUid__ = local.dashboard_uid
    __panelId__      = "2"
  }
}
