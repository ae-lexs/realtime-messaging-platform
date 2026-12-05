#!/usr/bin/env bash
# Tests for scripts/govulncheck.sh in its judging mode: each case is recorded
# govulncheck output (`-format json`) plus a waiver file, which the check must
# pass or fail. No scan and no network: the scan itself runs in `make govulncheck`.
# Fixtures in fixtures/govulncheck/ are real govulncheck v1.10.0 runs
# (DB 2026-12-04T21:12:45Z), trimmed to the config message and the findings,
# one call trace per ID:
#   a30343f-8-called.json: main before #100, 8 called vulnerabilities.
#   9e25bd4-0-called.json: main after #100, 0 called; GO-2026-5932 at module
#   level only, fixed only at a pseudo-version.
# The cases without a recorded run (a called finding with no tagged fix) are
# built below from that GO-2026-5932 finding, with a call frame added.
# Usage: scripts/tests/govulncheck.test.sh (run by `make script-test` and the govulncheck CI job)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
FX="${HERE}/tests/fixtures/govulncheck"
T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "${T}"' EXIT

pass=0; fail=0
record() { # name ok output
  if [[ $2 == ok ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %s\n' "${s}" "$1"
  [[ ${s} == PASS ]] || sed 's/^/       /' <<<"$3"
}
check() { # name expected-exit expected-text scan-file waivers-file
  out="$(GOVULNCHECK_WAIVERS="$5" "${HERE}/govulncheck.sh" "$4" 2>&1)"; rc=$?
  if [[ ${rc} -eq $2 ]] && grep -qF -- "$3" <<<"${out}"; then r=ok; else r="rc=${rc}"; fi
  record "$1 (want $2)" "${r}" "${out}"
}
waivers() { printf '%s' "$1" >"${T}/waivers.json"; echo "${T}/waivers.json"; }
scan() { printf '%s\n' "$@" >"${T}/scan.json"; echo "${T}/scan.json"; }

CONFIG='{"config":{"protocol_version":"v1.0.0","scanner_name":"govulncheck","scanner_version":"v1.10.0","db":"https://vuln.go.dev","db_last_modified":"2026-12-04T21:12:45Z","go_version":"go1.26.11","scan_level":"symbol","scan_mode":"source"}}'
FRAMES='{"module":"golang.org/x/crypto","version":"v0.58.0","package":"golang.org/x/crypto/ssh","function":"NewServerConn","position":{"filename":"ssh/server.go","line":10}},{"module":"github.com/aelexs/realtime-messaging-platform","package":"github.com/aelexs/realtime-messaging-platform/internal/x","function":"Serve","position":{"filename":"internal/x/x.go","line":42}}'
NOFIX_PSEUDO="{\"finding\":{\"osv\":\"GO-2026-5932\",\"fixed_version\":\"v0.58.1-0.20261009181718-2f1f834330b2\",\"trace\":[${FRAMES}]}}"
NOFIX_NONE="{\"finding\":{\"osv\":\"GO-2026-5932\",\"trace\":[${FRAMES}]}}"
TAGGED='{"finding":{"osv":"GO-2026-6443","fixed_version":"v1.83.2","trace":[{"module":"google.golang.org/grpc","version":"v1.83.1","package":"google.golang.org/grpc","function":"Serve","receiver":"*Server","position":{"filename":"server.go","line":1}}]}}'
ISSUE='https://github.com/ae-lexs/realtime-messaging-platform/issues/94'
W_FUTURE="[{\"id\":\"GO-2026-5932\",\"reason\":\"no tagged release\",\"issue\":\"${ISSUE}\",\"expires\":\"2099-12-31\"}]"
NONE="$(waivers '[]')"; cp "${NONE}" "${T}/none.json"; NONE="${T}/none.json"

# Recorded runs.
check "a30343f: 8 called vulnerabilities fail"        1 "8 called vulnerabilities" "${FX}/a30343f-8-called.json" "${NONE}"
check "a30343f: the failure names each ID"            1 "GO-2026-6443" "${FX}/a30343f-8-called.json" "${NONE}"
check "a30343f: the failure names the fixed version"  1 "fixed in v1.83.2" "${FX}/a30343f-8-called.json" "${NONE}"
check "9e25bd4: 0 called passes"                      0 "govulncheck: PASS" "${FX}/9e25bd4-0-called.json" "${NONE}"
check "9e25bd4: module-level findings are listed"     0 "GO-2026-5932" "${FX}/9e25bd4-0-called.json" "${NONE}"
check "the committed waiver file is valid"            0 "govulncheck: PASS" "${FX}/9e25bd4-0-called.json" "${HERE}/govulncheck-waivers.json"

# Waivers: only for a called finding with no tagged fix, with an issue and an expiry.
check "called, no tagged fix, unwaived fails"         1 "GO-2026-5932" "$(scan "${CONFIG}" "${NOFIX_PSEUDO}")" "${NONE}"
check "called, pseudo-version fix, waived passes"     0 "waived GO-2026-5932" "$(scan "${CONFIG}" "${NOFIX_PSEUDO}")" "$(waivers "${W_FUTURE}")"
check "called, no fix at all, waived passes"          0 "waived GO-2026-5932" "$(scan "${CONFIG}" "${NOFIX_NONE}")" "$(waivers "${W_FUTURE}")"
check "an expired waiver fails"                       1 "expired" "$(scan "${CONFIG}" "${NOFIX_PSEUDO}")" \
  "$(waivers "[{\"id\":\"GO-2026-5932\",\"reason\":\"r\",\"issue\":\"${ISSUE}\",\"expires\":\"2000-01-01\"}]")"
check "an unused waiver fails (module level only)"    1 "unused" "${FX}/9e25bd4-0-called.json" "$(waivers "${W_FUTURE}")"
check "a waiver for a tagged fix fails"               1 "has a tagged fix" "$(scan "${CONFIG}" "${TAGGED}")" \
  "$(waivers "[{\"id\":\"GO-2026-6443\",\"reason\":\"r\",\"issue\":\"${ISSUE}\",\"expires\":\"2099-12-31\"}]")"

# A waiver file that can't be read or isn't the known shape is a refusal, never "no waivers" (K1).
check "waiver without an issue link fails closed"     2 "issue" "${FX}/9e25bd4-0-called.json" \
  "$(waivers '[{"id":"GO-2026-5932","reason":"r","expires":"2099-12-31"}]')"
check "waiver issue not a link fails closed"          2 "issue" "${FX}/9e25bd4-0-called.json" \
  "$(waivers '[{"id":"GO-2026-5932","reason":"r","issue":"#94","expires":"2099-12-31"}]')"
check "waiver without a reason fails closed"          2 "reason" "${FX}/9e25bd4-0-called.json" \
  "$(waivers "[{\"id\":\"GO-2026-5932\",\"reason\":\" \",\"issue\":\"${ISSUE}\",\"expires\":\"2099-12-31\"}]")"
check "waiver expiry not a date fails closed"         2 "expires" "${FX}/9e25bd4-0-called.json" \
  "$(waivers "[{\"id\":\"GO-2026-5932\",\"reason\":\"r\",\"issue\":\"${ISSUE}\",\"expires\":\"2099-13-01\"}]")"
check "waiver id not a GO id fails closed"            2 "id" "${FX}/9e25bd4-0-called.json" \
  "$(waivers "[{\"id\":\"CVE-2026-1\",\"reason\":\"r\",\"issue\":\"${ISSUE}\",\"expires\":\"2099-12-31\"}]")"
check "waiver with an unknown key fails closed"       2 "unknown" "${FX}/9e25bd4-0-called.json" \
  "$(waivers "[{\"id\":\"GO-2026-5932\",\"reason\":\"r\",\"issue\":\"${ISSUE}\",\"expires\":\"2099-12-31\",\"owner\":\"x\"}]")"
check "a duplicate waiver fails closed"               2 "duplicate" "${FX}/9e25bd4-0-called.json" \
  "$(waivers "[${W_FUTURE:1:${#W_FUTURE}-2},${W_FUTURE:1:${#W_FUTURE}-2}]")"
check "waiver file an object fails closed"            2 "not a JSON list" "${FX}/9e25bd4-0-called.json" "$(waivers '{}')"
check "waiver file empty fails closed"                2 "not JSON" "${FX}/9e25bd4-0-called.json" "$(waivers '')"
check "waiver file missing fails closed"              2 "waiver" "${FX}/9e25bd4-0-called.json" "${T}/nope.json"

# Scan output it can't read is a refusal, never a pass (K1).
check "output without a config message fails closed"  2 "config" "$(scan "${NOFIX_PSEUDO}")" "${NONE}"
check "output scanned below symbol level fails closed" 2 "scan_level" "$(scan "${CONFIG/\"symbol\"/\"module\"}")" "${NONE}"
check "output not JSON fails closed"                  2 "not JSON" "$(scan 'Your code is affected')" "${NONE}"
check "output empty fails closed"                     2 "config" "$(printf '' >"${T}/empty.json"; echo "${T}/empty.json")" "${NONE}"
check "a finding without a trace fails closed"        2 "trace" "$(scan "${CONFIG}" '{"finding":{"osv":"GO-2026-1","trace":[]}}')" "${NONE}"
check "scan output file missing fails closed"         2 "usage" "${T}/nope-scan.json" "${NONE}"

out="$(GOVULNCHECK_WAIVERS="${NONE}" "${HERE}/govulncheck.sh" a b 2>&1)"; rc=$?
[[ ${rc} -eq 2 ]] && grep -qF "usage" <<<"${out}" && r=ok || r="rc=${rc}"; record "two arguments (want 2)" "${r}" "${out}"

echo "govulncheck: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
