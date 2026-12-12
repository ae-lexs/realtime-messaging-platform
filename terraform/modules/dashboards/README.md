# dashboards

A Cloud Monitoring dashboard of one service's golden signals (ADR-012 §5.4),
every panel in PromQL so it carries over to Grafana (#60). The dashboard is the
JSON template `golden-signals.json.tftpl`; `scripts/dashboard-check.sh` checks it
offline (PromQL only; dotted metric names selected with `{__name__="..."}`).

| Tile | Query, per `rpc.method`, REST and gRPC |
|---|---|
| Traffic | `rate` of `http.server.request.duration_count`, `rpc.server.call.duration_count` |
| Errors (server faults) | REST `5xx`; gRPC `UNKNOWN`, `DEADLINE_EXCEEDED`, `UNIMPLEMENTED`, `INTERNAL`, `UNAVAILABLE`, `DATA_LOSS`; as a ratio of all requests |
| Client errors | REST `4xx`; gRPC any other non-`OK`; as a ratio |
| Latency p50, p95, p99 | successful requests only (REST `2xx`, gRPC `OK`) |
| Latency p95, failed | REST non-`2xx`, gRPC non-`OK` |
| Saturation | container CPU and non-evictable memory against requests, per container in the namespace |

Writing PromQL for these series: Managed Prometheus keeps the dots in metric
names and label keys. Select a metric with `{__name__="http.server.request.duration_count"}`,
quote label keys (`by ("rpc.method")`, `{"http.response.status_code"=~"5.."}`),
and never use a regex on `__name__` (refused).

Reading the charts (#71):

- **Gaps.** Every dataset sets `minAlignmentPeriod: 60s` (the export interval), the PromQL step. The ratios are `errors / all`, with no zero-fill: an RPC with no errors in the window draws no line rather than a 0, and an idle stretch draws no points.
- **Legend names** say the protocol: `REST <rpc.method>` and `gRPC <rpc.method>` (`legendTemplate`, written `$${rpc.method}` in the template because `templatefile` would otherwise interpolate it).
- **Unrouted requests** (an unknown path or method, no `rpc.method`) are labelled `(unrouted)` in the same tiles: each per-RPC query is wrapped in `label_replace(<query>, "rpc.method", "(unrouted)", "rpc.method", "")`.
- **No position 0.** No tile writes `xPos` or `yPos` as 0: the API drops it, so every later plan showed a change.

`scripts/dashboard-check.sh` refuses a template that breaks any of these.

## Usage

```hcl
module "dashboards" {
  source      = "../../modules/dashboards"
  project_id  = var.project_id
  name_prefix = "messaging-dev"
}
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.9.0, < 2.0.0 |
| google | >= 6.0 |

## Providers

| Name | Version |
|------|---------|
| google | >= 6.0 |

## Resources

| Name | Type |
|------|------|
| [google_monitoring_dashboard.golden_signals](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/monitoring_dashboard) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| name\_prefix | Prefix for the dashboard display name (e.g. messaging-dev). | `string` | n/a | yes |
| project\_id | GCP project that holds the dashboard and the Managed Prometheus series. | `string` | n/a | yes |
| job | Prometheus `job` label of the service to chart (its Kubernetes Deployment name). | `string` | `"chatmgmt"` | no |
| namespace | Kubernetes namespace whose containers the saturation tiles chart. | `string` | `"messaging"` | no |
| rate\_window | PromQL range for rate() in every tile. At least 4x the 60 s export interval, so a rate always spans several samples. | `string` | `"5m"` | no |

## Outputs

| Name | Description |
|------|-------------|
| dashboard\_id | The resource ID of the dashboard (projects/{number}/dashboards/{id}). |
<!-- END_TF_DOCS -->
