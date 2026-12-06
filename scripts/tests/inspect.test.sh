#!/usr/bin/env bash
# Tests for scripts/inspect.sh's credential handling (#37): opt-in impersonation
# through IMPERSONATE_SA, failing closed. Offline: stub gcloud, curl and docker on
# PATH log their arguments and the impersonation variable; no Google API and no
# container are reached. The live check (an impersonated read works, a write is
# denied) runs on a deployed stack, #47.
# Usage: scripts/tests/inspect.test.sh (run by `make script-test`)
#   INSPECT=<path> runs the cases against another copy of the script.
set -uo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
INSPECT="${INSPECT:-${HERE}/inspect.sh}"
tmp_dir T
trap 'rm -rf "${T}"' EXIT
LOG="${T}/calls.log"; mkdir -p "${T}/bin"

# gcloud: a token, an empty log list, and the effective impersonation property
# (STUB_PROPERTY overrides it, to model impersonation that is not in effect).
cat >"${T}/bin/gcloud" <<'EOF'
#!/usr/bin/env bash
echo "gcloud $* | imp=${CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT:-}" >>"${STUB_LOG}"
case "$*" in
  "auth print-access-token"*) echo stub-token ;;
  "config get-value auth/impersonate_service_account"*) echo "${STUB_PROPERTY-${CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT:-}}" ;;
  "logging read"*) echo '[]' ;;
esac
EOF
cat >"${T}/bin/curl" <<'EOF'
#!/usr/bin/env bash
echo "curl $*" >>"${STUB_LOG}"
echo '{"name":"projects/p/databases/d/documents/users/u1","updateTime":"t","fields":{"display_name":{"stringValue":"A"}}}'
EOF
# docker prints one line: with no output at all, the host pipeline's grep -v
# fails under pipefail and the run exits 1 (also true on main; not this test's subject).
cat >"${T}/bin/docker" <<'EOF'
#!/usr/bin/env bash
echo "docker $*" >>"${STUB_LOG}"
echo "toolbox output"
EOF
chmod +x "${T}/bin/"*

pass=0; fail=0
check() { # name condition-exit-status
  if [[ "$2" -eq 0 ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %s\n' "${s}" "$1"
  [[ ${s} == PASS ]] || { sed 's/^/       /' "${LOG}"; sed 's/^/       out: /' <<<"${out}"; }
}
# run [VAR=value ...] -- args: a clean environment plus the stubs on PATH
run() {
  : >"${LOG}"
  local envs=(); while [[ "$1" != -- ]]; do envs+=("$1"); shift; done; shift
  out="$(env -i PATH="${T}/bin:/usr/bin:/bin" HOME="${T}" STUB_LOG="${LOG}" PROJECT_ID=proj-x \
    ${envs[@]+"${envs[@]}"} bash "${INSPECT}" "$@" 2>&1)"; rc=$?
}

# (a) Unset, inside the toolbox: byte-identical to the script before #37. The
# expected output and call log were captured from main's inspect.sh with these stubs.
same() { [[ "$1" == "$2" ]] && echo 0 || echo 1; }
WANT_OUT='{
  "id": "users/u1",
  "updateTime": "t",
  "fields": {
    "display_name": "A"
  }
}'
WANT_LOG='gcloud auth print-access-token | imp=
curl -sS -H Authorization: Bearer stub-token https://firestore.googleapis.com/v1/projects/proj-x/databases/messaging-dev/documents/users/u1'
run IN_TOOLBOX=1 -- doc users/u1
check "unset: doc succeeds"                                    $(( rc != 0 ))
check "unset: output is exactly as before"                     $(same "${out}" "${WANT_OUT}")
check "unset: the calls are exactly as before (no impersonation, no property read)" $(same "$(cat "${LOG}")" "${WANT_LOG}")

# (b) Set and in effect, inside the toolbox: both credential paths impersonate.
SA=viewer@proj-x.iam.gserviceaccount.com
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT="${SA}" -- doc users/u1
check "set: doc succeeds"                                      $(( rc != 0 ))
check "set: the token is minted as the viewer"                 $(grep -q "print-access-token | imp=${SA}" "${LOG}"; echo $?)
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT="${SA}" -- logs 'severity>=ERROR'
check "set: logs reads as the viewer"                          $(grep -q "logging read .* | imp=${SA}" "${LOG}"; echo $?)

# (c) Set, but impersonation not in effect: exit 3 with the refusal, before any
# token is minted or anything is read. Each half of the check fails on its own.
refused() { # name
  check "$1: exits 3"                                          $(( rc != 3 ))
  check "$1: says why"                                         $(grep -q 'impersonation is not in effect; nothing was read\|impersonation is not in effect (gcloud reports' <<<"${out}"; echo $?)
  check "$1: no token minted, nothing read"                    $(grep -q 'print-access-token\|logging read\|^curl' "${LOG}"; echo $(( $? == 0 )))
}
OTHER=other@proj-x.iam.gserviceaccount.com
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT="${SA}" STUB_PROPERTY= -- doc users/u1
refused "variable set, gcloud's property empty"
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" STUB_PROPERTY="${SA}" -- logs 'severity>=ERROR'
refused "property right, variable not forwarded"
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" -- logs 'severity>=ERROR'
refused "neither in effect"
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT="${OTHER}" -- doc users/u1
refused "a different account"

# (d) On the host: the docker command is exactly as before when unset (captured
# from main's inspect.sh), and gains the two -e options, before `toolbox`, when set.
BASE='docker compose run --rm -T -e IN_TOOLBOX=1 -e PROJECT_ID=proj-x -e FIRESTORE_DATABASE=messaging-dev'
run -- doc users/u1
check "host, unset: the docker command is exactly as before"   $(same "$(cat "${LOG}")" "${BASE} toolbox bash scripts/inspect.sh doc users/u1")
run IMPERSONATE_SA="${SA}" -- doc users/u1
check "host, set: docker gets both variables, before toolbox"  $(same "$(cat "${LOG}")" "${BASE} -e IMPERSONATE_SA=${SA} -e CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT=${SA} toolbox bash scripts/inspect.sh doc users/u1")

echo "inspect: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
