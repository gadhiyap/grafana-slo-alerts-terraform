#!/bin/sh
# Tests the module's own PromQL against made-up traffic. Needs Terraform and Docker.
set -eu
cd "$(dirname "$0")/.."

terraform console <<'HCL' | tr -d '"' | base64 -d > tests/rules.json
base64encode(jsonencode({ groups = [{ name = "slo", rules = [{ record = "error_ratio_5m", expr = replace(module.demo_shop.error_ratio_query, "$window", "5m") }, { record = "error_ratio_1h", expr = replace(module.demo_shop.error_ratio_query, "$window", "1h") }, { record = "metrics_missing", expr = module.demo_shop.metrics_missing_query }] }] }))
HCL

docker run --rm -v "$PWD/tests:/tests:ro" --entrypoint promtool prom/prometheus:v3.17.0 test rules /tests/promql.yaml
