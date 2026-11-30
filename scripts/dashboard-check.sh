#!/usr/bin/env bash
# Check a Cloud Monitoring dashboard definition (#60): PromQL only; dotted
# metric names selected with {__name__="..."}; dotted label keys quoted. Any
# dotted identifier left after removing quoted strings is refused.
#
# Why: the dashboard must carry over to Grafana, so every dataset is a
# timeSeriesQuery.prometheusQuery (no MQL, no monitoring filters). Managed
# Prometheus stores OpenTelemetry names with their dots
# (http.server.request.duration_count) and refuses =~ on __name__, so a bare
# dotted name or a name regex returns nothing (live read, 2026-11-30; ADR-012).
#
# Usage: scripts/dashboard-check.sh <dashboard.json | template.json.tftpl>
#   A .tftpl is rendered first with sample values for its variables.
set -euo pipefail
f="${1:?usage: dashboard-check.sh <file>}"
[[ -s "${f}" ]] || { echo "dashboard-check: missing or empty: ${f}" >&2; exit 1; }

json="$(sed -e 's/\${job}/chatmgmt/g' -e 's/\${namespace}/messaging/g' \
            -e 's/\${rate_window}/5m/g' -e 's/\${display_name}/check/g' "${f}")"
jq -e . >/dev/null <<<"${json}" || { echo "dashboard-check: not valid JSON after rendering: ${f}" >&2; exit 1; }

problems="$(jq -r '
  [.mosaicLayout.tiles[] | .widget as $w | ($w.title // "untitled") as $t |
    ([$w | .. | objects | select(has("dataSets")) | .dataSets[]]) as $ds |
    if ($ds | length) == 0 then "\($t): no dataset"
    else $ds[] |
      if (.timeSeriesQuery | type) != "object" then "\($t): a dataset without timeSeriesQuery"
      elif ((.timeSeriesQuery | keys) - ["prometheusQuery", "unitOverride"]) != [] then
        "\($t): non-PromQL query (\((.timeSeriesQuery | keys) - ["prometheusQuery", "unitOverride"] | join(",")))"
      elif (.timeSeriesQuery.prometheusQuery // "") == "" then "\($t): empty prometheusQuery"
      else
        .timeSeriesQuery.prometheusQuery as $q |
        if ($q | test("__name__\\s*[=!]~")) then "\($t): regex on __name__ (Managed Prometheus refuses it)"
        elif ($q | gsub("\"[^\"]*\""; "\"\"") | test("(^|[^A-Za-z0-9_.])[A-Za-z_][A-Za-z0-9_]*\\.[A-Za-z_]")) then
          "\($t): bare dotted identifier (a metric name outside {__name__=\"...\"}, or an unquoted label key)"
        else empty end
      end
    end
  ] | .[]' <<<"${json}")"

if [[ -n "${problems}" ]]; then
  echo "${problems}" | sed 's/^/dashboard-check: /' >&2
  exit 1
fi
n="$(jq '[.mosaicLayout.tiles[].widget | .. | objects | select(has("dataSets")) | .dataSets[]] | length' <<<"${json}")"
echo "dashboard-check: ok, ${n} PromQL dataset(s) in $(jq '.mosaicLayout.tiles | length' <<<"${json}") tile(s): ${f##*/}"
