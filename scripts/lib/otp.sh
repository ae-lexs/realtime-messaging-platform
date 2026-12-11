# shellcheck shell=bash
# Read a fresh OTP from the chatmgmt log (#144). The live flow scripts run in
# the toolbox against a dev deploy whose SMS provider only logs the code
# (internal/chatmgmt/adapter/log_sms.go): one JSON line per delivery, with msg
# "otp delivery (log-only)", phone masked to "***" plus its last 4 digits, and
# otp.
#
#   . "${BASH_SOURCE%/*}/lib/otp.sh"
#   mark="$(otp_mark "${phone}")" || fail "..."     # before the request
#   ... request the OTP ...
#   otp="$(otp_wait "${phone}" "${mark}")" || fail "..."
#
# Why a mark: the newest delivery line in the log may belong to an earlier
# request (another phone, or this phone's previous code), so "wait until a line
# is there" returns a stale OTP at once. otp_wait waits for a line for this
# phone that differs from the one marked before the request. A fixed sleep
# before the read raced a freshly started pod (dev window 4, 2026-12-11).
#
# otp_mark PHONE [SINCE]   prints the newest delivery line for PHONE (empty if
#                          none). A failed log read returns 2: never an empty
#                          mark, which would accept a stale line.
# otp_wait PHONE MARK [SINCE]
#                          polls the log OTP_WAIT_SECONDS / OTP_POLL_SECONDS
#                          times (defaults 30 and 1: 30 polls, 1 s apart) until
#                          a delivery line for PHONE differs from MARK and
#                          carries an OTP; prints it. Each poll is one
#                          `kubectl logs` call, so the wall time is the polls
#                          plus their API round trips, longer than
#                          OTP_WAIT_SECONDS. A failed read while polling is
#                          "not yet". Returns 1 after the last poll, 2 on bad
#                          input.
# SINCE is kubectl's --since window (default 2m). NAMESPACE defaults to messaging.

__otp_masked() { # PHONE -> the masked form log_sms.go writes
  if (( ${#1} <= 4 )); then printf '****'; else printf '***%s' "${1: -4}"; fi
}

# __otp_last PHONE SINCE: the newest delivery line for PHONE, or nothing.
# Returns 2 when the log or jq can't be read (K1).
__otp_last() {
  local masked logs lines
  masked="$(__otp_masked "$1")"
  logs="$(kubectl -n "${NAMESPACE:-messaging}" logs deployment/chatmgmt --since="$2")" || return 2
  # fromjson? skips lines that aren't JSON (kubectl notices, a stack trace).
  lines="$(jq -R -c --arg m "${masked}" \
    'fromjson? | select(type == "object" and .msg == "otp delivery (log-only)" and .phone == $m)' \
    <<<"${logs}")" || return 2
  [[ -n "${lines}" ]] || return 0
  printf '%s\n' "${lines##*$'\n'}"
}

otp_mark() {
  local phone="${1:-}" since="${2:-2m}" line
  if [[ -z "${phone}" ]]; then
    echo "otp: FAILED CLOSED, otp_mark needs a phone" >&2
    return 2
  fi
  line="$(__otp_last "${phone}" "${since}")" || {
    echo "otp: FAILED CLOSED, could not read the chatmgmt log to mark $(__otp_masked "${phone}")" >&2
    return 2
  }
  printf '%s\n' "${line}"
}

otp_wait() {
  local phone="${1:-}" mark="${2:-}" since="${3:-2m}" wait="${OTP_WAIT_SECONDS:-30}" poll="${OTP_POLL_SECONDS:-1}"
  local tries i line otp
  if [[ -z "${phone}" ]]; then
    echo "otp: FAILED CLOSED, otp_wait needs a phone" >&2
    return 2
  fi
  if [[ ! "${wait}" =~ ^[1-9][0-9]*$ || ! "${poll}" =~ ^[1-9][0-9]*$ ]]; then
    echo "otp: FAILED CLOSED, OTP_WAIT_SECONDS and OTP_POLL_SECONDS must be positive whole seconds (got ${wait}, ${poll})" >&2
    return 2
  fi
  tries=$(( wait / poll )); (( tries >= 1 )) || tries=1
  for (( i = 0; i < tries; i++ )); do
    if line="$(__otp_last "${phone}" "${since}")" && [[ -n "${line}" && "${line}" != "${mark}" ]]; then
      otp="$(jq -r '.otp | strings' <<<"${line}")" || otp=""
      if [[ -n "${otp}" && "${otp}" != "null" ]]; then
        printf '%s\n' "${otp}"
        return 0
      fi
    fi
    if (( i + 1 < tries )); then sleep "${poll}"; fi   # no sleep after the last poll
  done
  echo "otp: no new OTP for $(__otp_masked "${phone}") in the chatmgmt log after ${tries} polls, ${poll}s apart" >&2
  return 1
}
