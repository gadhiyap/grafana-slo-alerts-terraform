mock_provider "grafana" {}

variables {
  service        = "checkout"
  slo_target     = 99.9
  error_query    = "sum(rate(http_requests_total{code=~\"5..\"}[$window]))"
  total_query    = "sum(rate(http_requests_total[$window]))"
  datasource_uid = "prometheus"
  folder_uid     = "slo"
  runbook_url    = "https://example.com/runbook"
}

run "thresholds_at_99_9" {
  command = plan
  module {
    source = "./modules/slo-burn-rate"
  }

  assert {
    condition = [for r in grafana_rule_group.burn_rate["page"].rule : jsondecode(r.data[2].model).expression] == [
      "$A > 0.0144 && $B > 0.0144",
      "$A > 0.006 && $B > 0.006",
    ]
    error_message = "The page rules must fire above 0.0144 (fast) and 0.006 (medium)."
  }

  assert {
    condition     = jsondecode(grafana_rule_group.burn_rate["ticket"].rule[0].data[2].model).expression == "$A > 0.001 && $B > 0.001"
    error_message = "The ticket rule must fire above 0.001."
  }

  assert {
    condition     = strcontains(grafana_rule_group.burn_rate["page"].rule[0].annotations.description, "Both are above 1.44%.")
    error_message = "The fast alert must show its threshold as a percentage."
  }
}

run "thresholds_at_99_99" {
  command = plan
  module {
    source = "./modules/slo-burn-rate"
  }
  variables {
    slo_target = 99.99
  }

  assert {
    condition = [for r in grafana_rule_group.burn_rate["page"].rule : jsondecode(r.data[2].model).expression] == [
      "$A > 0.00144 && $B > 0.00144",
      "$A > 0.0006 && $B > 0.0006",
    ]
    error_message = "The page rules must fire above 0.00144 (fast) and 0.0006 (medium)."
  }
}

# A target this strict must not turn into "1.44e-04", or lose digits to rounding.
run "thresholds_at_99_999" {
  command = plan
  module {
    source = "./modules/slo-burn-rate"
  }
  variables {
    slo_target = 99.999
  }

  assert {
    condition = [for r in grafana_rule_group.burn_rate["page"].rule : jsondecode(r.data[2].model).expression] == [
      "$A > 0.000144 && $B > 0.000144",
      "$A > 0.00006 && $B > 0.00006",
    ]
    error_message = "The page rules must fire above 0.000144 (fast) and 0.00006 (medium)."
  }

  assert {
    condition     = jsondecode(grafana_rule_group.burn_rate["ticket"].rule[0].data[2].model).expression == "$A > 0.00001 && $B > 0.00001"
    error_message = "The ticket rule must fire above 0.00001."
  }
}

run "windows" {
  command = plan
  module {
    source = "./modules/slo-burn-rate"
  }

  assert {
    condition = {
      for r in concat(grafana_rule_group.burn_rate["page"].rule, grafana_rule_group.burn_rate["ticket"].rule) :
      r.labels.burn => [for d in slice(r.data, 0, 2) : regex("\\[(\\w+)\\]", jsondecode(d.model).expr)[0]]
      } == {
      fast   = ["1h", "5m"]
      medium = ["6h", "30m"]
      slow   = ["3d", "6h"]
    }
    error_message = "Each rule must use its own long and short window."
  }
}

run "metrics_missing" {
  command = plan
  module {
    source = "./modules/slo-burn-rate"
  }

  assert {
    condition     = jsondecode(grafana_rule_group.metrics_missing.rule[0].data[0].model).expr == "absent(sum(rate(http_requests_total[5m]))) or vector(0)"
    error_message = "The metrics missing rule must check total_query over 5 minutes."
  }

  assert {
    condition     = grafana_rule_group.metrics_missing.rule[0].labels.severity == "page"
    error_message = "Missing metrics must page."
  }

  assert {
    condition     = alltrue([for g in grafana_rule_group.burn_rate : alltrue([for r in g.rule : r.no_data_state == "KeepLast"])])
    error_message = "A firing burn-rate alert must keep firing when its data stops."
  }
}

run "rejects_100_percent" {
  command = plan
  module {
    source = "./modules/slo-burn-rate"
  }
  variables {
    slo_target = 100
  }
  expect_failures = [var.slo_target]
}

run "rejects_query_without_window" {
  command = plan
  module {
    source = "./modules/slo-burn-rate"
  }
  variables {
    total_query = "sum(rate(http_requests_total[5m]))"
  }
  expect_failures = [var.total_query]
}
