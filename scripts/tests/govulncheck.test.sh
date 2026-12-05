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
# The temp folder is made on its own line and checked before the trap (#94 review F2).
T="$(mktemp -d)" || { echo "govulncheck.test: cannot create a temp folder" >&2; exit 2; }
[[ -n "${T}" && -d "${T}" ]] || { echo "govulncheck.test: cannot create a temp folder" >&2; exit 2; }
T="$(cd "${T}" && pwd -P)" || { echo "govulncheck.test: cannot resolve the temp folder" >&2; exit 2; }
trap 'rm -rf "${T}"' EXIT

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
# One waiver: id reason issue expires [extra JSON members]. Built with printf, not
# inline in "$(...)": bash brace-expands a {a,b} nested that way.
waiver() { local extra="${5:+,$5}"; waivers "$(printf '[{"id":"%s","reason":"%s","issue":"%s","expires":"%s"%s}]' "$1" "$2" "$3" "$4" "${extra}")"; }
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
  "$(waiver GO-2026-5932 r "${ISSUE}" 2000-01-01)"
check "an unused waiver fails (module level only)"    1 "unused" "${FX}/9e25bd4-0-called.json" "$(waivers "${W_FUTURE}")"
check "a waiver for a tagged fix fails"               1 "has a tagged fix" "$(scan "${CONFIG}" "${TAGGED}")" \
  "$(waiver GO-2026-6443 r "${ISSUE}" 2099-12-31)"

# One advisory, called in two modules (#94 review F1). The waiver is decided per
# module: it applies only if no called finding for that ID has a tagged fix, in
# either order, and every module is named.
TAGGED_B='{"finding":{"osv":"GO-2026-5932","fixed_version":"v1.2.0","trace":[{"module":"example.com/b","version":"v1.1.0","package":"example.com/b","function":"Do","position":{"filename":"b.go","line":3}}]}}'
NOFIX_B='{"finding":{"osv":"GO-2026-5932","trace":[{"module":"example.com/b","version":"v1.1.0","package":"example.com/b","function":"Do","position":{"filename":"b.go","line":3}}]}}'
check "two modules, one with a tagged fix, waived, order A,B fails" 1 "has a tagged fix (v1.2.0)" \
  "$(scan "${CONFIG}" "${NOFIX_PSEUDO}" "${TAGGED_B}")" "$(waivers "${W_FUTURE}")"
check "two modules, one with a tagged fix, waived, order B,A fails" 1 "has a tagged fix (v1.2.0)" \
  "$(scan "${CONFIG}" "${TAGGED_B}" "${NOFIX_PSEUDO}")" "$(waivers "${W_FUTURE}")"
check "two modules, one with a tagged fix: names the other module" 1 "golang.org/x/crypto@v0.58.0" \
  "$(scan "${CONFIG}" "${TAGGED_B}" "${NOFIX_PSEUDO}")" "$(waivers "${W_FUTURE}")"
check "two modules, no tagged fix in either, waived passes"  0 "example.com/b@v1.1.0" \
  "$(scan "${CONFIG}" "${NOFIX_PSEUDO}" "${NOFIX_B}")" "$(waivers "${W_FUTURE}")"

# A waiver file that can't be read or isn't the known shape is a refusal, never "no waivers" (K1).
check "waiver without an issue link fails closed"     2 "issue" "${FX}/9e25bd4-0-called.json" \
  "$(waivers '[{"id":"GO-2026-5932","reason":"r","expires":"2099-12-31"}]')"
check "waiver issue not a link fails closed"          2 "issue" "${FX}/9e25bd4-0-called.json" \
  "$(waiver GO-2026-5932 r '#94' 2099-12-31)"
check "waiver without a reason fails closed"          2 "reason" "${FX}/9e25bd4-0-called.json" \
  "$(waiver GO-2026-5932 ' ' "${ISSUE}" 2099-12-31)"
check "waiver expiry not a date fails closed"         2 "expires" "${FX}/9e25bd4-0-called.json" \
  "$(waiver GO-2026-5932 r "${ISSUE}" 2099-13-01)"
check "waiver id not a GO id fails closed"            2 "id" "${FX}/9e25bd4-0-called.json" \
  "$(waiver CVE-2026-1 r "${ISSUE}" 2099-12-31)"
check "waiver with an unknown key fails closed"       2 "unknown" "${FX}/9e25bd4-0-called.json" \
  "$(waiver GO-2026-5932 r "${ISSUE}" 2099-12-31 '"owner":"x"')"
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

# A temp folder that can't be made stops the script before any cleanup (#94
# review F2, K3): run from a sentinel folder with a mktemp that always fails;
# the script exits 2 and the sentinel is still there.
if ! { mkdir -p "${T}/shim" "${T}/sentinel" && touch "${T}/sentinel/keep" \
  && printf '#!/bin/sh\nexit 1\n' >"${T}/shim/mktemp" && chmod +x "${T}/shim/mktemp"; }; then
  echo "govulncheck.test: cannot set up the failing-mktemp case" >&2; exit 2
fi
out="$(cd "${T}/sentinel" && PATH="${T}/shim:${PATH}" GOVULNCHECK_WAIVERS="${NONE}" \
  "${HERE}/govulncheck.sh" "${FX}/9e25bd4-0-called.json" 2>&1)"; rc=$?
[[ ${rc} -eq 2 && -f "${T}/sentinel/keep" ]] && grep -qF "temp folder" <<<"${out}" && r=ok || r="rc=${rc}, sentinel $([[ -f "${T}/sentinel/keep" ]] && echo kept || echo REMOVED)"
record "mktemp fails: exit 2, the current folder kept (want 2)" "${r}" "${out}"

out="$(GOVULNCHECK_WAIVERS="${NONE}" "${HERE}/govulncheck.sh" a b 2>&1)"; rc=$?
[[ ${rc} -eq 2 ]] && grep -qF "usage" <<<"${out}" && r=ok || r="rc=${rc}"; record "two arguments (want 2)" "${r}" "${out}"

echo "govulncheck: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
