#!/usr/bin/env bash
# Tests for scripts/dashboard-check.sh (#60): a Cloud Monitoring dashboard is
# PromQL only (every dataset a timeSeriesQuery.prometheusQuery, for Grafana
# later) and selects dotted metric names with {__name__="..."}, because Managed
# Prometheus stores them with their dots and refuses =~ on __name__ (live read,
# 2026-11-30). Offline: fixtures plus the module's real template.
# #71: every dataset sets the query step; no zero-fill; every per-RPC dataset
# names its protocol in a legend and labels unrouted series; no zero tile
# position; a .tftpl renders $${ as ${, as templatefile does. A refusal is
# checked for its own message, not only the exit status.
# Usage: scripts/tests/dashboard-check.test.sh (run by `make script-test`)
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
CHECK="${CHECK:-${HERE}/scripts/dashboard-check.sh}"
FX="${HERE}/scripts/tests/fixtures/dashboard"
TEMPLATE="${HERE}/terraform/modules/dashboards/golden-signals.json.tftpl"

pass=0; fail=0
expect() { # name want-exit file [message the output must contain]
  local name="$1" want="$2" file="$3" msg="${4:-}" out rc s
  out="$(bash "${CHECK}" "${file}" 2>&1)"; rc=$?
  if [[ ${rc} -eq ${want} ]] && { [[ -z "${msg}" ]] || grep -qF -- "${msg}" <<<"${out}"; }; then
    pass=$((pass+1)); s=PASS
  else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %-52s exit=%s (want %s)  %s\n' "${s}" "${name}" "${rc}" "${want}" "$(tail -1 <<<"${out}")"
}
expect "a PromQL-only dashboard passes"                 0 "${FX}/good.json"
expect "a non-PromQL dataset is refused"                1 "${FX}/non-promql.json" "non-PromQL"
expect "a bare dotted metric name is refused"           1 "${FX}/bare-dotted-name.json" "bare dotted"
expect "a regex on __name__ is refused"                 1 "${FX}/regex-name.json" "regex on __name__"
expect "a tile with no dataset is refused"              1 "${FX}/no-datasets.json" "no dataset"
expect "an unquoted dotted label key is refused"        1 "${FX}/unquoted-label-key.json" "bare dotted"
expect "any bare dotted metric name is refused"         1 "${FX}/other-dotted-name.json" "bare dotted"
expect "a server-fault tile that follows the rule passes" 0 "${FX}/fault-rule-ok.json"
expect "a server-fault tile counting CANCELLED is refused" 1 "${FX}/fault-rule-cancelled.json" "CANCELLED must not"
expect "a server-fault tile without DEADLINE_EXCEEDED is refused" 1 "${FX}/fault-rule-no-deadline.json" "DEADLINE_EXCEEDED must"
expect "a REST server-fault query matching 499 is refused" 1 "${FX}/fault-rule-rest-499.json" "499 must not"
expect "a REST server-fault query missing 504 is refused" 1 "${FX}/fault-rule-rest-no-504.json" "504 must count"
expect "a dataset with no query step is refused"        1 "${FX}/no-step.json" "no minAlignmentPeriod"
expect "a non-RPC dataset with no query step is refused" 1 "${FX}/no-step-other.json" "no minAlignmentPeriod"
expect "a zero-filled ratio is refused"                 1 "${FX}/zero-fill.json" "zero-fill"
expect "a per-RPC dataset with no legend is refused"    1 "${FX}/no-legend.json" "legendTemplate"
expect "a REST dataset with a gRPC legend is refused"   1 "${FX}/wrong-protocol-legend.json" "legendTemplate"
expect "a legend without the method label is refused"   1 "${FX}/legend-no-label.json" "legendTemplate"
expect "an escaped legend in a .json is refused"        1 "${FX}/legend-escaped.json" "legendTemplate"
expect "an escaped legend in a .tftpl renders and passes" 0 "${FX}/legend-escaped.json.tftpl"
expect "a per-RPC query with no unrouted label is refused" 1 "${FX}/no-unrouted.json" "(unrouted)"
expect "a tile at position 0 is refused"                1 "${FX}/zero-position.json" "position 0"
expect "the golden-signals template passes"             0 "${TEMPLATE}"
echo "dashboard-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
