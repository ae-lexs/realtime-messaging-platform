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
# Readability (#71, Alexis, 2026-11-30): every dataset sets the query step
# (minAlignmentPeriod) to 60s, the export interval, so a stretch with no sample
# has no point; no query zero-fills (`or … * 0`); every per-RPC dataset
# (grouped by "rpc.method") labels series with no rpc.method "(unrouted)",
# copies the label to rpc_method once, and names its protocol in its legend,
# `REST ${metric.labels.rpc_method}` for http.server.* and
# `gRPC ${metric.labels.rpc_method}` for rpc.server.* (the console renders
# `${rpc.method}` and `${rpc_method}` empty: #71 attempt 2's live probe); no
# tile writes xPos or yPos 0, which the API drops, so every later plan showed
# a change (#67 N7).
#
# Usage: scripts/dashboard-check.sh <dashboard.json | template.json.tftpl>
#   A .tftpl is rendered first with sample values for its variables, and its
#   $${ escape becomes ${, as templatefile renders it; a ${ left that is not
#   one of the module's variables is refused, since templatefile would fail on
#   it. A .json is read as is.
set -euo pipefail
f="${1:?usage: dashboard-check.sh <file>}"
[[ -s "${f}" ]] || { echo "dashboard-check: missing or empty: ${f}" >&2; exit 1; }

if [[ "${f}" == *.tftpl ]]; then
  # $${ is set aside first, so an escaped ${job} stays literal, as in templatefile.
  rendered="$(sed -e 's/\$\${/\x01/g' \
              -e 's/\${job}/chatmgmt/g' -e 's/\${namespace}/messaging/g' \
              -e 's/\${rate_window}/5m/g' -e 's/\${display_name}/check/g' "${f}")"
  if grep -qF '${' <<<"${rendered}"; then
    echo "dashboard-check: unescaped \${ in a template (templatefile would interpolate it; write \$\${): ${f}" >&2
    exit 1
  fi
  json="$(sed -e 's/\x01/${/g' <<<"${rendered}")"
else
  json="$(cat "${f}")"
fi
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
        else empty end,
        (if (.minAlignmentPeriod // "") != "60s" then
           "\($t): minAlignmentPeriod must be \"60s\", the export interval and the query step (got \"\(.minAlignmentPeriod // "")\")"
         else empty end),
        (if ($q | test("\\*\\s*0([^0-9.]|$)")) then
           "\($t): zero-fill (`* 0`) draws a 0 line where there is no data; drop it"
         else empty end),
        (if ($q | test("by\\s*\\([^)]*\"rpc\\.method\"")) then
           (if ($q | test("http\\.server\\.")) then "REST" elif ($q | test("rpc\\.server\\.")) then "gRPC" else null end) as $proto |
           (if $proto == null then "\($t): a per-RPC dataset on neither http.server.* nor rpc.server.*"
            elif (.legendTemplate // "") != "\($proto) ${metric.labels.rpc_method}" then
              "\($t): legendTemplate must be \"\($proto) ${metric.labels.rpc_method}\" (got \"\(.legendTemplate // "")\")"
            else empty end),
           ($q | (capture("^label_replace\\((?<in>.*), \"rpc_method\", \"\\$1\", \"rpc\\.method\", \"\\(\\.\\*\\)\"\\)$") // null)) as $c |
           (if $c == null or ($c.in | test(", \"rpc_method\", \"\\$1\", \"rpc\\.method\", \"\\(\\.\\*\\)\"\\)$")) then
              "\($t): a per-RPC query must end in one copy to rpc_method for the legend: label_replace(<query>, \"rpc_method\", \"$1\", \"rpc.method\", \"(.*)\")"
            elif ($c.in | test("^label_replace\\(.*, \"rpc\\.method\", \"\\(unrouted\\)\", \"rpc\\.method\", \"\"\\)$") | not) then
              "\($t): inside the copy, a per-RPC query must label series with no rpc.method \"(unrouted)\": label_replace(<query>, \"rpc.method\", \"(unrouted)\", \"rpc.method\", \"\")"
            else empty end)
         else empty end)
      end
    end
  ] | .[]' <<<"${json}")"

# The server-fault rule (#60 D1 a; #70, Alexis, 2026-11-30): a server-fault
# tile counts gRPC DEADLINE_EXCEEDED but not CANCELLED, and REST 504 but not
# 499 (grpc-gateway's status for CANCELLED). Each status regex is tested the
# way PromQL anchors it: the whole value, ^(...)$.
problems+=$'\n'"$(jq -r '
  def matches($re; $v): ($v | test("^(" + $re + ")$"));
  [.mosaicLayout.tiles[] | .widget as $w | ($w.title // "") as $t
    | select($t | startswith("Errors: server-fault"))
    | [$w | .. | objects | select(has("dataSets")) | .dataSets[] | .timeSeriesQuery.prometheusQuery // ""] as $qs
    | ([$qs[] | capture("\"rpc\\.response\\.status_code\"=~\"(?<re>[^\"]*)\"") | .re] | first) as $g
    | ([$qs[] | capture("\"http\\.response\\.status_code\"=~\"(?<re>[^\"]*)\"") | .re] | first) as $h
    | (if $g == null then "\($t): no gRPC status matcher"
       elif (matches($g; "DEADLINE_EXCEEDED") | not) then "\($t): gRPC DEADLINE_EXCEEDED must count as a server fault"
       elif matches($g; "CANCELLED") then "\($t): gRPC CANCELLED must not count as a server fault"
       else empty end),
      (if $h == null then "\($t): no REST status matcher"
       elif (matches($h; "504") | not) then "\($t): REST 504 must count as a server fault"
       elif matches($h; "499") then "\($t): REST 499 must not count as a server fault"
       else empty end)
  ] | .[]' <<<"${json}")"
# The API drops a 0 xPos or yPos (its default), so writing one made every plan
# after apply show a change (#67 N7, live 2026-11-30): leave them out.
problems+=$'\n'"$(jq -r '
  [.mosaicLayout.tiles[] | select(.xPos == 0 or .yPos == 0)
    | "\(.widget.title // "untitled"): xPos or yPos written as position 0; leave it out (the API drops it, so every plan shows a change)"
  ] | .[]' <<<"${json}")"
problems="$(sed '/^$/d' <<<"${problems}")"

if [[ -n "${problems}" ]]; then
  echo "${problems}" | sed 's/^/dashboard-check: /' >&2
  exit 1
fi
n="$(jq '[.mosaicLayout.tiles[].widget | .. | objects | select(has("dataSets")) | .dataSets[]] | length' <<<"${json}")"
echo "dashboard-check: ok, ${n} PromQL dataset(s) in $(jq '.mosaicLayout.tiles | length' <<<"${json}") tile(s): ${f##*/}"
