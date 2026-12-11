#!/usr/bin/env bash
# Tests for scripts/lib/otp.sh (#144). Offline: a stub `kubectl` on PATH plays
# a sequence of pod logs, one per call (log.1, log.2, ...; log.last after the
# numbered ones run out), and fails the calls listed in STUB_FAIL.
# Usage: scripts/tests/otp.test.sh (run by the repo's make target for script tests)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT
mkdir -p "${T}/bin" || exit 2

cat >"${T}/bin/kubectl" <<'STUB'
#!/usr/bin/env bash
n="$(cat "${STUB_DIR}/count" 2>/dev/null || echo 0)"; n=$((n + 1)); echo "${n}" >"${STUB_DIR}/count"
printf '%s\n' "$*" >>"${STUB_DIR}/args"
for f in ${STUB_FAIL:-}; do
  if [[ "${f}" == "${n}" ]]; then echo "stub kubectl: call ${n} fails" >&2; exit 1; fi
done
log="${STUB_DIR}/log.${n}"
[[ -f "${log}" ]] || log="${STUB_DIR}/log.last"
[[ -f "${log}" ]] && cat "${log}"
exit 0
STUB
chmod +x "${T}/bin/kubectl"

PHONE="+525512344560"   # masked in the log as ***4560
line() { # masked otp time
  printf '{"time":"%s","level":"INFO","msg":"otp delivery (log-only)","phone":"%s","otp":%s}\n' "$3" "$1" "$2"
}
L1="$(line '***4560' '"111111"' 2026-12-11T10:00:01Z)"
L2="$(line '***4560' '"222222"' 2026-12-11T10:00:05Z)"
LO="$(line '***4561' '"999999"' 2026-12-11T10:00:06Z)"
LN="$(line '***4560' 'null' 2026-12-11T10:00:07Z)"

n=0
scenario() { # name; then log.<i> contents from stdin blocks via set_log
  n=$((n + 1)); D="${T}/s${n}"; mkdir -p "${D}" || exit 2
}
set_log() { printf '%s\n' "${@:2}" >"${D}/log.$1"; }

pass=0; fail=0
call() { # function args... ; runs in a fresh shell with the helper sourced
  out="$(PATH="${T}/bin:${PATH}" STUB_DIR="${D}" STUB_FAIL="${FAILS:-}" OTP_POLL_SECONDS=1 OTP_WAIT_SECONDS="${WAIT:-3}" \
    bash -c '. "$1" || exit 9; shift
    mark_then_wait() { local m; m="$(otp_mark "$1")" || return 7; otp_wait "$1" "${m}"; }
    "$@"' _ "${HERE}/lib/otp.sh" "$@" 2>"${D}/err")"; rc=$?
  err="$(cat "${D}/err")"
}
check() { # name want-rc want-stdout [want-stderr-substring]
  local s
  if [[ ${rc} -eq $2 && "${out}" == "$3" && "${err}" == *"${4:-}"* ]]; then pass=$((pass + 1)); s=PASS; else fail=$((fail + 1)); s=FAIL; fi
  printf '%-4s %-64s want=%s got=%s\n' "${s}" "$1" "$2" "${rc}"
  [[ ${s} == PASS ]] || printf '       out=[%s] err=[%s]\n' "${out}" "${err}"
}

# --- otp_wait
scenario; set_log 1 "x"; set_log 2 "x"; set_log last "${L1}"
call otp_wait "${PHONE}" ""
check "the line appears on the third poll: its OTP"                0 "111111"

scenario; set_log last "${L1}"
call otp_wait "${PHONE}" "${L1}"
check "only the marked (stale) line: waits, then times out"        1 "" "no new OTP for ***4560"

scenario; set_log last "${L1}" "${L2}"
call otp_wait "${PHONE}" "${L1}"
check "a new line after the mark: the new OTP"                     0 "222222"

scenario; set_log last "${L1}" "${LO}"
call otp_wait "${PHONE}" "${L1}"
check "another phone's new line is ignored"                        1 "" "no new OTP for ***4560"

scenario; set_log last "${L1}" "${LN}"
call otp_wait "${PHONE}" "${L1}"
check "a new line with otp null is not an OTP"                     1 "" "no new OTP"

scenario; set_log last "not json" '{"msg":"something else","phone":"***4560","otp":"555555"}' "${L2}"
call otp_wait "${PHONE}" ""
check "non-JSON and other messages are skipped"                    0 "222222"

scenario; set_log last "${L2}"; FAILS="1 2"
call otp_wait "${PHONE}" ""
check "a failed log read while waiting is 'not yet'"               0 "222222"
FAILS=""

scenario; set_log last "${L1}"
call otp_wait "${PHONE}" "" 10m
grep -q -- '--since=10m' "${D}/args" && s=PASS || s=FAIL
[[ ${s} == PASS ]] && pass=$((pass + 1)) || fail=$((fail + 1)); printf '%-4s %-64s\n' "${s}" "SINCE reaches kubectl (--since=10m)"
scenario; set_log last "${L1}"
call otp_wait "${PHONE}" ""
grep -q -- '--since=2m' "${D}/args" && grep -q 'logs deployment/chatmgmt' "${D}/args" && s=PASS || s=FAIL
[[ ${s} == PASS ]] && pass=$((pass + 1)) || fail=$((fail + 1)); printf '%-4s %-64s\n' "${s}" "default window is 2m, on deployment/chatmgmt"

scenario; set_log last "${L1}"
call otp_wait "" ""
check "no phone: refused"                                          2 "" "FAILED CLOSED"
scenario; set_log last "${L1}"; WAIT=abc
call otp_wait "${PHONE}" ""
check "a non-numeric OTP_WAIT_SECONDS: refused"                    2 "" "FAILED CLOSED"
WAIT=0
call otp_wait "${PHONE}" ""
check "OTP_WAIT_SECONDS=0: refused"                                2 "" "FAILED CLOSED"
WAIT=""

# --- otp_mark
scenario; set_log last "${L1}" "${LO}" "${L2}"
call otp_mark "${PHONE}"
check "mark: the newest line for this phone"                       0 "${L2}"
scenario; set_log last "${LO}"
call otp_mark "${PHONE}"
check "mark: no line for this phone is an empty mark"              0 ""
scenario; set_log last "${L1}"; FAILS="1"
call otp_mark "${PHONE}"
check "mark: a failed log read is refused, never an empty mark"    2 "" "FAILED CLOSED"
FAILS=""
scenario
call otp_mark ""
check "mark: no phone: refused"                                    2 "" "FAILED CLOSED"

# --- the sequence the scripts run: mark, a request, wait
scenario; set_log 1 "${L1}"; set_log 2 "${L1}"; set_log last "${L1}" "${L2}"
call mark_then_wait "${PHONE}"
check "mark then wait: a second OTP for the same phone, not the first" 0 "222222"

# --- K1: jq failing is a refusal at the mark (a stub jq on PATH that fails)
mkdir -p "${T}/badjq" || exit 2
printf '#!/usr/bin/env bash\necho "stub jq: fails" >&2\nexit 5\n' >"${T}/badjq/jq"
chmod +x "${T}/badjq/jq"
scenario; set_log last "${L1}"
out="$(PATH="${T}/badjq:${T}/bin:${PATH}" STUB_DIR="${D}" bash -c '. "$1" || exit 9; otp_mark "$2"' _ "${HERE}/lib/otp.sh" "${PHONE}" 2>"${D}/err")"; rc=$?
err="$(cat "${D}/err")"
check "mark: a failing jq is refused, never an empty mark"         2 "" "FAILED CLOSED"

# --- K3: the live flows stop on a failed registration. register runs in $(...),
# so its fail exits only the subshell unless the caller's own status stops the
# run. A stub kubectl whose log read fails makes the first otp_mark fail; the
# flow must exit non-zero before it reports the first user registered, and must
# not go on to register the next user (one log read only).
mkdir -p "${T}/flowbin" || exit 2
cat >"${T}/flowbin/kubectl" <<'STUB'
#!/usr/bin/env bash
case " $* " in
  *" port-forward "*) exit 0 ;;
  *" logs "*) echo "logs" >>"${STUB_DIR}/logs-calls"; echo "stub kubectl: logs fail" >&2; exit 1 ;;
esac
exit 0
STUB
cat >"${T}/flowbin/curl" <<'STUB'
#!/usr/bin/env bash
case " $* " in
  *"/healthz"*) exit 0 ;;
esac
echo "stub curl: unexpected request: $*" >&2
printf '000'
STUB
chmod +x "${T}/flowbin/kubectl" "${T}/flowbin/curl"
for flow in chat-flow listchats-flow; do
  scenario
  out="$(PATH="${T}/flowbin:${PATH}" STUB_DIR="${D}" PHONE_A=+525512340001 PHONE_B=+525512340002 PHONE_C=+525512340003 \
    bash "${HERE}/${flow}.sh" 2>"${D}/err")"; rc=$?
  err="$(cat "${D}/err")"
  reads="$(grep -c . "${D}/logs-calls" 2>/dev/null || echo 0)"
  if [[ ${rc} -ne 0 && "${out}" != *"registered"* && "${err}" == *"could not read the chatmgmt log"* && ${reads} -eq 1 ]]; then
    pass=$((pass + 1)); s=PASS
  else
    fail=$((fail + 1)); s=FAIL
  fi
  printf '%-4s %-64s rc=%s reads=%s\n' "${s}" "${flow}.sh: a failed OTP read stops the whole run" "${rc}" "${reads}"
  [[ ${s} == PASS ]] || printf '       out=[%s]\n' "$(tail -3 <<<"${out}")"
done

echo "otp.test: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
