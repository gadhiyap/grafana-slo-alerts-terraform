locals {
  prometheus  = { type = "prometheus", uid = "prometheus" }
  error_ratio = module.demo_shop.error_ratio_query
  budget      = module.demo_shop.error_budget
  burn_rates  = module.demo_shop.burn_rates

  windows = distinct(flatten([for rate in local.burn_rates : [rate.short, rate.long]]))
}

resource "grafana_apps_dashboard_dashboard_v1beta1" "slo" {
  metadata {
    uid        = local.dashboard_uid
    folder_uid = grafana_folder.slo.uid
  }

  spec {
    title = "SLO overview: demo-shop"

    json = jsonencode({
      title         = "SLO overview: demo-shop"
      uid           = local.dashboard_uid
      schemaVersion = 42
      refresh       = "30s"
      time          = { from = "now-1h", to = "now" }

      panels = [
        {
          id          = 1
          type        = "stat"
          title       = "30-day budget spent in the last hour"
          description = "Assumes steady traffic. The fast alert fires at 2%."
          datasource  = local.prometheus
          gridPos     = { x = 0, y = 0, w = 9, h = 8 }
          targets = [{
            refId   = "A"
            instant = true
            expr    = "(${replace(local.error_ratio, "$window", "1h")}) / ${local.budget} / (30 * 24)"
          }]
          fieldConfig = {
            defaults = {
              unit     = "percentunit"
              decimals = 1
              thresholds = {
                mode = "absolute"
                steps = [
                  { color = "green", value = null },
                  { color = "red", value = 0.02 },
                ]
              }
            }
          }
        },
        {
          id          = 2
          type        = "timeseries"
          title       = "Burn rate by window"
          description = "1x spends the whole budget in exactly 30 days. An alert fires when both of its windows are above its line."
          datasource  = local.prometheus
          gridPos     = { x = 9, y = 0, w = 15, h = 8 }
          interval    = "15s"
          targets = [for window in local.windows : {
            refId        = "W${window}"
            legendFormat = window
            expr         = "(${replace(local.error_ratio, "$window", window)}) / ${local.budget}"
          }]
          fieldConfig = {
            defaults = {
              unit   = "x"
              min    = 0
              custom = { thresholdsStyle = { mode = "dashed" } }
              thresholds = {
                mode = "absolute"
                steps = [
                  { color = "transparent", value = null },
                  { color = "yellow", value = local.burn_rates.slow.factor },
                  { color = "orange", value = local.burn_rates.medium.factor },
                  { color = "red", value = local.burn_rates.fast.factor },
                ]
              }
            }
          }
        },
        {
          id         = 3
          type       = "alertlist"
          title      = "Alerts"
          gridPos    = { x = 0, y = 8, w = 9, h = 8 }
          datasource = null
          options = {
            viewMode    = "list"
            groupMode   = "default"
            maxItems    = 20
            sortOrder   = 1
            folder      = { uid = grafana_folder.slo.uid, title = grafana_folder.slo.title }
            stateFilter = { firing = true, pending = true, normal = true, error = true, noData = false }
          }
        },
        {
          id         = 4
          type       = "timeseries"
          title      = "Requests per second by status code"
          datasource = local.prometheus
          gridPos    = { x = 9, y = 8, w = 15, h = 8 }
          interval   = "15s"
          targets = [{
            refId        = "A"
            legendFormat = "{{code}}"
            expr         = "sum by (code) (rate(http_requests_total{service=\"demo-shop\"}[1m]))"
          }]
          fieldConfig = {
            defaults = {
              unit   = "reqps"
              min    = 0
              custom = { fillOpacity = 20, stacking = { mode = "normal" } }
            }
            overrides = [for code, color in { "200" = "green", "500" = "red" } : {
              matcher    = { id = "byName", options = code }
              properties = [{ id = "color", value = { mode = "fixed", fixedColor = color } }]
            }]
          }
        },
      ]
    })
  }
}
