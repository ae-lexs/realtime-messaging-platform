#!/usr/bin/env bash
# Tests for scripts/dashboard-check.sh (#60): a Cloud Monitoring dashboard is
# PromQL only (every dataset a timeSeriesQuery.prometheusQuery, for Grafana
# later) and selects dotted metric names with {__name__="..."}, because Managed
# Prometheus stores them with their dots and refuses =~ on __name__ (live read,
# 2026-11-30). Offline: fixtures plus the module's real template.
# #71: every dataset sets the query step to 60s; no zero-fill; every per-RPC
# dataset names its protocol in a legend the console resolves
# (${metric.labels.rpc_method}, attempt 2's live probe) and labels unrouted
# series, then copies the label to rpc_method; no zero tile position; a .tftpl
# renders $${ as ${, as templatefile does, and an unescaped ${ is refused.
# Each rule has its empty, missing, malformed and duplicate cases. A refusal
# is checked for its own message, not only the exit status.
# Usage: scripts/tests/dashboard-check.test.sh (run by `make script-test`)
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
CHECK="${CHECK:-${HERE}/scripts/dashboard-check.sh}"
FX="${HERE}/scripts/tests/fixtures/dashboard"
TEMPLATE="${HERE}/terraform/modules/dashboards/golden-signals.json.tftpl"

pass=0; fail=0
expect() { # name want-exit file [message the output must contain]
  local name="$1" want="$2" file="$3" msg="${4:-}" out rc s ok=1
  out="$(bash "${CHECK}" "${file}" 2>&1)"; rc=$?
  [[ ${rc} -eq ${want} ]] || ok=0
  if [[ -n "${msg}" ]]; then
    grep -qF -- "${msg}" <<<"${out}" || ok=0
    # only (#71's cases): every output line carries the message, so a fixture
    # can't pass on another rule's complaint.
    if [[ -n "${ONLY:-}" ]] && grep -vqF -- "${msg}" <<<"${out}"; then ok=0; fi
  fi
  if [[ ${ok} -eq 1 ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %-52s exit=%s (want %s)  %s\n' "${s}" "${name}" "${rc}" "${want}" "$(tail -1 <<<"${out}")"
}
only() { ONLY=1 expect "$@"; }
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
STEP='minAlignmentPeriod must be "60s"'
only   "a dataset with no query step is refused"        1 "${FX}/no-step.json" "${STEP}"
only   "a non-RPC dataset with no query step is refused" 1 "${FX}/no-step-other.json" "${STEP}"
only   "an empty query step is refused"                 1 "${FX}/step-empty.json" "${STEP}"
only   "a query step in minutes is refused"             1 "${FX}/step-malformed.json" "${STEP}"
only   "a query step other than 60s is refused"         1 "${FX}/step-other.json" "${STEP}"
only   "a duplicated step key ending wrong is refused"  1 "${FX}/step-duplicate.json" "${STEP}"
only   "a zero-filled ratio is refused"                 1 "${FX}/zero-fill.json" "zero-fill"
only   "a zero-fill with no space is refused"           1 "${FX}/zero-fill-nospace.json" "zero-fill"
only   "a per-RPC dataset with no legend is refused"    1 "${FX}/no-legend.json" "legendTemplate"
only   "a REST dataset with a gRPC legend is refused"   1 "${FX}/wrong-protocol-legend.json" "legendTemplate"
only   "a legend without the method label is refused"   1 "${FX}/legend-no-label.json" "legendTemplate"
only   "an escaped legend in a .json is refused"        1 "${FX}/legend-escaped.json" "legendTemplate"
only   "an empty legend is refused"                     1 "${FX}/legend-empty.json" "legendTemplate"
only   "the dotted legend key is refused (renders empty)" 1 "${FX}/legend-dotted.json" "legendTemplate"
only   "a bare legend key is refused (renders empty)"   1 "${FX}/legend-bare-key.json" "legendTemplate"
only   "a duplicated protocol word is refused"          1 "${FX}/legend-duplicate.json" "legendTemplate"
only   "an escaped legend in a .tftpl renders and passes" 0 "${FX}/legend-escaped.json.tftpl"
only   "an unescaped legend in a .tftpl is refused"     1 "${FX}/legend-unescaped.json.tftpl" "unescaped"
only   "a per-RPC query with neither wrapper is refused" 1 "${FX}/no-unrouted.json" "copy to rpc_method"
only   "a per-RPC query with no copy to rpc_method is refused" 1 "${FX}/no-copy.json" "copy to rpc_method"
only   "a copy with no unrouted label is refused"       1 "${FX}/copy-only.json" "(unrouted)"
only   "a copy applied twice is refused"                1 "${FX}/copy-twice.json" "copy to rpc_method"
only   "a copy with another regex is refused"           1 "${FX}/copy-malformed.json" "copy to rpc_method"
only   "a tile at position 0 is refused"                1 "${FX}/zero-position.json" "position 0"
only   "a tile at yPos 0 is refused"                    1 "${FX}/zero-y-position.json" "position 0"
only   "a duplicated position key ending 0 is refused"  1 "${FX}/position-duplicate.json" "position 0"
only   "an empty file is refused"                       1 "${FX}/empty.json" "missing or empty"
only   "a missing file is refused"                      1 "${FX}/does-not-exist.json" "missing or empty"
expect "the golden-signals template passes"             0 "${TEMPLATE}"
echo "dashboard-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
