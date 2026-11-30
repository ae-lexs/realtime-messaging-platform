#!/usr/bin/env bash
# Tests for scripts/dashboard-check.sh (#60): a Cloud Monitoring dashboard is
# PromQL only (every dataset a timeSeriesQuery.prometheusQuery, for Grafana
# later) and selects dotted metric names with {__name__="..."}, because Managed
# Prometheus stores them with their dots and refuses =~ on __name__ (live read,
# 2026-11-30). Offline: fixtures plus the module's real template.
# Usage: scripts/tests/dashboard-check.test.sh (run by `make script-test`)
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
CHECK="${CHECK:-${HERE}/scripts/dashboard-check.sh}"
FX="${HERE}/scripts/tests/fixtures/dashboard"
TEMPLATE="${HERE}/terraform/modules/dashboards/golden-signals.json.tftpl"

pass=0; fail=0
expect() { # name want-exit file
  local name="$1" want="$2" file="$3" out rc s
  out="$(bash "${CHECK}" "${file}" 2>&1)"; rc=$?
  if [[ ${rc} -eq ${want} ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %-52s exit=%s (want %s)  %s\n' "${s}" "${name}" "${rc}" "${want}" "$(tail -1 <<<"${out}")"
}
expect "a PromQL-only dashboard passes"                 0 "${FX}/good.json"
expect "a non-PromQL dataset is refused"                1 "${FX}/non-promql.json"
expect "a bare dotted metric name is refused"           1 "${FX}/bare-dotted-name.json"
expect "a regex on __name__ is refused"                 1 "${FX}/regex-name.json"
expect "a tile with no dataset is refused"              1 "${FX}/no-datasets.json"
expect "an unquoted dotted label key is refused"        1 "${FX}/unquoted-label-key.json"
expect "any bare dotted metric name is refused"         1 "${FX}/other-dotted-name.json"
expect "a server-fault tile that follows the rule passes" 0 "${FX}/fault-rule-ok.json"
expect "a server-fault tile counting CANCELLED is refused" 1 "${FX}/fault-rule-cancelled.json"
expect "a server-fault tile without DEADLINE_EXCEEDED is refused" 1 "${FX}/fault-rule-no-deadline.json"
expect "a REST server-fault query matching 499 is refused" 1 "${FX}/fault-rule-rest-499.json"
expect "a REST server-fault query missing 504 is refused" 1 "${FX}/fault-rule-rest-no-504.json"
expect "the golden-signals template passes"             0 "${TEMPLATE}"
echo "dashboard-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
