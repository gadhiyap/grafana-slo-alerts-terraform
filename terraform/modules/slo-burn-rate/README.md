# slo-burn-rate

Four Grafana alert rules for one service: three for error budget burn, and one for when the service stops reporting.

```hcl
module "checkout" {
  source = "github.com/gadhiyap/grafana-slo-alerts-terraform//terraform/modules/slo-burn-rate?ref=v0.1.0"

  service        = "checkout"
  slo_target     = 99.9
  error_query    = "sum(rate(http_requests_total{service=\"checkout\", code=~\"5..\"}[$window]))"
  total_query    = "sum(rate(http_requests_total{service=\"checkout\"}[$window]))"
  datasource_uid = "prometheus"
  folder_uid     = grafana_folder.slo.uid
  runbook_url    = "https://example.com/runbooks/checkout"
}
```

Needs Terraform 1.9 or later and the `grafana/grafana` provider 5.3 or later.

## Alerts

| Alert | Severity | Fires when | Threshold at 99.9% |
| --- | --- | --- | --- |
| fast error budget burn | page | 1h and 5m windows are above 14.4x | 0.0144 |
| medium error budget burn | page | 6h and 30m windows are above 6x | 0.006 |
| slow error budget burn | ticket | 3d and 6h windows are above 1x | 0.001 |
| metrics missing | page | `total_query` returns nothing for 5 minutes, then 2 more | |

Every alert has the labels `service` and `severity`, so you can route on them. The burn alerts also have `burn`.

No traffic counts as no errors, and does not fire anything. If a service dies while a burn alert is firing, that alert keeps firing until the metrics are back.

## Inputs

| Name | Required | What it is |
| --- | --- | --- |
| `service` | yes | Service name, used in rule names and as a label |
| `slo_target` | yes | Success target in percent over 30 days |
| `error_query` | yes | PromQL for failed requests per second, one series, with `[$window]` as the range |
| `total_query` | yes | PromQL for all requests per second, one series, with `[$window]` as the range |
| `datasource_uid` | yes | Prometheus or Mimir data source |
| `folder_uid` | yes | Grafana folder for the rules |
| `runbook_url` | yes | Link on every alert |
| `labels` | no | Extra labels |
| `annotations` | no | Extra annotations, such as a dashboard link |

## Outputs

| Name | What it is |
| --- | --- |
| `error_budget` | Allowed error ratio, 0.001 for 99.9% |
| `error_ratio_query` | PromQL for the error ratio, with `$window` as the range |
| `metrics_missing_query` | PromQL that is 1 when the service has stopped reporting, otherwise 0 |
| `burn_rates` | Windows, burn rate and severity of each alert |

## Limits

- `total_query` adds up all instances, so the missing alert stays quiet while at least one of them still reports. Alert on `up` for single instances.
- The queries read the raw counters. Record the error ratios first if you have a lot of traffic or many services.
