# grafana-slo-alerts-terraform

SLO burn-rate alerts for Grafana, written as a reusable Terraform module, plus an alert for when the service stops reporting at all. A small demo stack runs on a laptop, so you can break a service and watch the alerts fire.

![Dashboard with the burn-rate alerts firing](docs/alert-firing.png)

## How to run it

You need Docker with Compose, and Terraform 1.9 or later.

```bash
docker compose up -d --wait
terraform -chdir=terraform init
terraform -chdir=terraform apply
```

Open <http://localhost:3000/d/slo-overview>. The demo service, `demo-shop`, gets about 10 requests a second.

To stop and delete everything:

```bash
docker compose down -v
rm terraform/terraform.tfstate*
```

To use the module for your own service, give it a name, a target and two queries:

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

The module puts each alert's own window in place of `$window`. Its [README](terraform/modules/slo-burn-rate/README.md) lists every input, output and alert.

`terraform/notifications.tf` replaces the whole notification policy tree. That is fine for the demo, but do not apply it to a Grafana you share with others.

## How to trigger the alert

Make half of the requests fail:

```bash
curl -X POST 'http://localhost:8080/fail?rate=0.5'
```

Watch the notification arrive:

```bash
docker compose logs -f webhook
```

Then fix the service:

```bash
curl -X POST 'http://localhost:8080/fail?rate=0'
```

In testing, the first page arrived 75 seconds after the failure began, with 8 minutes of healthy traffic before it. It resolved about 6 minutes after the fix, once the 5-minute window was clean. With more healthy history the page takes a little longer, because the 1-hour window has more good requests to outweigh.

On a new stack all windows hold the same few minutes of data, so the medium and slow alerts fire too. With days of history they separate.

## When the service goes silent

A service that is down sends no metrics, so it has no error rate either. A fourth alert, **metrics missing**, covers that. Stop the service to see it:

```bash
docker compose stop demo
```

In testing, the page arrived 6 minutes 44 seconds after the stop: about 5 minutes until the metrics count as missing, then a 2-minute wait so that a Prometheus restart does not page. Start the service again with `docker compose start demo`.

Two similar cases must not look the same:

- **No traffic.** The counters are still there but do not move. That counts as no errors, and nothing fires.
- **Fails, then dies.** A burn-rate alert that is already firing stays on until the metrics are back. An earlier version of the module got this wrong: Grafana sent "resolved" about 6 minutes after the service had died.

## Tests

```bash
terraform -chdir=terraform test
terraform/tests/promql.sh
```

The first checks the rules that the module writes: 99.9% must give 0.0144, 0.006 and 0.001, and stricter targets must not lose digits. It needs no Grafana. The second needs Docker. It runs the module's own queries in `promtool` against made-up traffic: healthy, failing, idle, dead and back again. CI runs both.

## Why burn-rate alerts instead of fixed thresholds

A 99.9% target over 30 days allows 0.1% of requests to fail. That is the error budget. The burn rate says how fast you are spending it: at 1x it lasts exactly 30 days, at 14.4x about 2 days.

A fixed threshold such as "errors above 1% for 5 minutes" does not know about the target. It pages for a short blip that costs almost nothing, and stays silent when 0.5% of requests fail all week, which spends the whole month's budget in 6 days.

| Severity | Long window | Short window | Burn rate | Budget spent in the long window |
| --- | --- | --- | --- | --- |
| Page | 1h | 5m | 14.4 | 2% |
| Page | 6h | 30m | 6 | 5% |
| Ticket | 3d | 6h | 1 | 10% |

An alert fires only when both windows are above the burn rate. The long window shows that the problem is big enough to matter. The short window shows that it is still happening, so the alert clears soon after the fix.

The windows and rates come from the [Google SRE Workbook, chapter 5](https://sre.google/workbook/alerting-on-slos/).

## What is left out

- **Recording rules.** Each alert queries the raw counter. With a lot of traffic or many services, record the error ratios first, because the 3-day query gets expensive.
- **One dead instance out of several.** The missing metrics alert looks at the whole service, so it stays quiet while any instance still reports. Alert on `up` for that.
- **Services with little traffic.** With a few requests an hour, one failure can look like a huge burn. They need longer windows or synthetic requests.
- **Budget left over 30 days.** It needs 30 days of data, which a laptop demo does not have.
- **Latency SLOs.** The module accepts any two queries, so "slow requests / all requests" should work, but the demo only covers errors.
- **Production setup.** State is a local file, and the Grafana image is made for demos and lets anyone in as admin. The ports listen on localhost only.
