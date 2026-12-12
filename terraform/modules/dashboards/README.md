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

- **When a query has no points.** Every dataset sets `minAlignmentPeriod: 60s`, the export interval, as the PromQL step. A query returns no point where a series it needs does not exist, and, on Managed Prometheus, where a latency quantile has no observations: on every tile when the pods are down or the scrape is missing; on a ratio while the pod has never exported an error series for that RPC (`errors / all` with no zero-fill, so no error since the pod started means no point); on the failed-latency tile for an RPC that has never failed; and, on Managed Prometheus, on every latency quantile of an idle RPC, whose series exist. Upstream Prometheus would return NaN for a quantile with no observations ([#150's promtool run](https://github.com/ae-lexs/realtime-messaging-platform/issues/150#issuecomment-7644580737)), but Managed Prometheus returns no series for it (`docs/artifacts/evidence/m71-dashboard.log`, lines 44-51 and 70-81).
- **When a query returns NaN.** Where the series exist but nothing moved in the window, a ratio of an idle RPC whose error series exists is 0/0, and PromQL returns a sample whose value is NaN, not an absence. #60's live check shows such samples as `"v":null` (`docs/artifacts/evidence/m60-dashboard.log`, lines 15 and 17), and #71's as `"NaN"` (`docs/artifacts/evidence/m71-dashboard.log`, lines 42-43 and 66-69).
- **An idle RPC's traffic reads 0, not a gap.** The services export cumulative counters every 60 s for every RPC seen since the pod started. While the pods are up, an RPC with no requests reads a traffic rate of 0, which is real data. A ratio whose error series exists, because the pod saw that error once, reads 0 while traffic goes on with no new errors. With no traffic at all, the RPC's ratios are NaN (or have no point, if no error series exists) and, on Managed Prometheus, its latency quantiles have no points. Only with no data at all (pods down or scrape missing) does the traffic tile have no points.
- **What the console draws.** The tiles are line charts, and two behaviours have been seen. Short holes inside a series are drawn across: a synthetic series present 5 minutes in every 10 drew one continuous line over its 5-minute holes, while a stacked-bar chart of the same data showed the holes and its hover read `-` there ([gap probe on #71](https://github.com/ae-lexs/realtime-messaging-platform/issues/71#issuecomment-7643439397)). Long stretches with no points show as empty space: in dev window 5's idle periods (05:53-06:00 and 06:09-06:23 UTC, `docs/artifacts/evidence/m71-dashboard.log`, lines 55-80), the ratio and latency tiles drew nothing, with no line at 0, and a NaN ratio drew the same as a missing series ([console read on #71](https://github.com/ae-lexs/realtime-messaging-platform/issues/71#issuecomment-7653495925)). So an unbroken line does not prove every minute has a point, and empty space can mean NaN or no points.
- **Legend names** say the protocol: `REST <method>`, `gRPC <method>`, or `REST (unrouted)`. The console's legend resolves `${metric.labels.<key>}`, but `${rpc.method}` and `${rpc_method}` render empty. So each per-RPC query copies the label to `rpc_method` (`label_replace(…, "rpc_method", "$1", "rpc.method", "(.*)")`) and the legend is `REST ${metric.labels.rpc_method}` or `gRPC ${metric.labels.rpc_method}`. The template writes `$${…}`, because `templatefile` would otherwise interpolate it.
- **Unrouted requests** (an unknown path or method, so no `rpc.method`) are labelled `(unrouted)` in the same tiles. Inside the copy, each per-RPC query is wrapped in `label_replace(<query>, "rpc.method", "(unrouted)", "rpc.method", "")`.
- **No position 0.** No tile writes `xPos` or `yPos` as 0. The API drops it, so every later plan showed a change.

`scripts/dashboard-check.sh` refuses a template where a dataset's step is not exactly `60s`; a query contains the literal `* 0` (with or without the space; other zero-fill spellings, such as `* 0.0` or `or vector(0)`, are not detected); a per-RPC dataset's legend or its two wrappers differ from the forms above; a tile writes position 0; or a `${` that is not one of the module's variables is left unescaped.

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
