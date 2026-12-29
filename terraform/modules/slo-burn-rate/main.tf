locals {
  # format() trims binary rounding, so the rules show 0.0144 and not 0.01439999.
  error_budget = tonumber(format("%.6g", (100 - var.slo_target) / 100))

  # budget_used is the share of a 30-day budget gone after one long window at this rate.
  burn_rates = {
    fast   = { severity = "page", long = "1h", short = "5m", factor = 14.4, budget_used = "2%" }
    medium = { severity = "page", long = "6h", short = "30m", factor = 6, budget_used = "5%" }
    slow   = { severity = "ticket", long = "3d", short = "6h", factor = 1, budget_used = "10%" }
  }

  thresholds = { for name, rate in local.burn_rates : name => tonumber(format("%.6g", rate.factor * local.error_budget)) }

  # "or vector(0)": no error series yet counts as 0 errors.
  # "clamp_min": no traffic gives 0. Without it 0/0 is NaN, which Grafana treats as firing.
  # So the ratio has no data only when the service has stopped reporting.
  error_ratio = "((${var.error_query}) or vector(0)) / clamp_min((${var.total_query}), 1e-9)"

  # 1 when total_query returns nothing, 0 when it returns anything, even no traffic.
  metrics_missing = "absent(${replace(var.total_query, "$window", "5m")}) or vector(0)"

  evaluation_seconds = { page = 60, ticket = 300 }
}

resource "grafana_rule_group" "burn_rate" {
  for_each = local.evaluation_seconds

  name             = "${var.service} SLO ${each.key}"
  folder_uid       = var.folder_uid
  interval_seconds = each.value

  dynamic "rule" {
    for_each = { for name, rate in local.burn_rates : name => rate if rate.severity == each.key }

    content {
      name           = "${var.service} ${rule.key} error budget burn"
      condition      = "C"
      for            = "0s"
      no_data_state  = "KeepLast" # A firing alert must not resolve because the service died.
      exec_err_state = "Error"

      labels = merge(var.labels, {
        service  = var.service
        severity = rule.value.severity
        burn     = rule.key
      })

      annotations = merge(var.annotations, {
        summary     = "${var.service} is spending its error budget at ${rule.value.factor}x the sustainable rate or faster"
        description = "Errors: {{ humanizePercentage $values.A.Value }} over ${rule.value.long}, {{ humanizePercentage $values.B.Value }} over ${rule.value.short}. Both are above ${format("%.4g", local.thresholds[rule.key] * 100)}%. At this rate ${rule.value.budget_used} of the 30-day budget goes every ${rule.value.long}."
        runbook_url = var.runbook_url
      })

      dynamic "data" {
        for_each = { A = rule.value.long, B = rule.value.short }

        content {
          ref_id         = data.key
          datasource_uid = var.datasource_uid

          relative_time_range {
            from = 600
            to   = 0
          }

          model = jsonencode({
            refId   = data.key
            expr    = replace(local.error_ratio, "$window", data.value)
            instant = true
            range   = false
          })
        }
      }

      data {
        ref_id         = "C"
        datasource_uid = "__expr__"

        relative_time_range {
          from = 0
          to   = 0
        }

        model = jsonencode({
          refId      = "C"
          type       = "math"
          expression = "$A > ${local.thresholds[rule.key]} && $B > ${local.thresholds[rule.key]}"
        })
      }
    }
  }
}

resource "grafana_rule_group" "metrics_missing" {
  name             = "${var.service} SLO metrics"
  folder_uid       = var.folder_uid
  interval_seconds = 60

  rule {
    name           = "${var.service} metrics missing"
    condition      = "C"
    for            = "2m" # After a Prometheus restart, rate() needs two scrapes before it has data.
    no_data_state  = "Alerting"
    exec_err_state = "Error"

    labels = merge(var.labels, {
      service  = var.service
      severity = "page"
    })

    annotations = merge(var.annotations, {
      summary     = "${var.service} has stopped reporting metrics"
      description = "No request metrics for at least 5 minutes. The service or its scrape is down, and the burn-rate alerts cannot see it until the metrics are back."
      runbook_url = var.runbook_url
    })

    data {
      ref_id         = "A"
      datasource_uid = var.datasource_uid

      relative_time_range {
        from = 600
        to   = 0
      }

      model = jsonencode({
        refId   = "A"
        expr    = local.metrics_missing
        instant = true
        range   = false
      })
    }

    data {
      ref_id         = "C"
      datasource_uid = "__expr__"

      relative_time_range {
        from = 0
        to   = 0
      }

      model = jsonencode({
        refId      = "C"
        type       = "math"
        expression = "$A > 0"
      })
    }
  }
}
