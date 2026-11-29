#!/usr/bin/env bash
# Tests for scripts/inspect.sh's credential handling (#37): opt-in impersonation
# through IMPERSONATE_SA, failing closed. Offline: stub gcloud, curl and docker on
# PATH log their arguments and the impersonation variable; no Google API and no
# container are reached. The live check (an impersonated read works, a write is
# denied) runs on a deployed stack, #47.
# Usage: scripts/tests/inspect.test.sh (run by `make script-test`)
#   INSPECT=<path> runs the cases against another copy of the script.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
INSPECT="${INSPECT:-${HERE}/inspect.sh}"
T="$(mktemp -d)"; trap 'rm -rf "${T}"' EXIT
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
cat >"${T}/bin/docker" <<'EOF'
#!/usr/bin/env bash
echo "docker $*" >>"${STUB_LOG}"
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

# (a) Unset, inside the toolbox: no impersonation anywhere; output as today.
run IN_TOOLBOX=1 -- doc users/u1
check "unset: doc succeeds"                                    $(( rc != 0 ))
check "unset: no call carries the impersonation variable"      $(grep -q 'imp=[^ ]' "${LOG}"; echo $(( $? == 0 )))
check "unset: no impersonation property read"                  $(grep -q 'config get-value auth/impersonate' "${LOG}"; echo $(( $? == 0 )))
check "unset: output unchanged (id and fields)"                $(grep -q '"display_name": "A"' <<<"${out}"; echo $?)

# (b) Set and in effect, inside the toolbox: both credential paths impersonate.
SA=viewer@proj-x.iam.gserviceaccount.com
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT="${SA}" -- doc users/u1
check "set: doc succeeds"                                      $(( rc != 0 ))
check "set: the token is minted as the viewer"                 $(grep -q "print-access-token | imp=${SA}" "${LOG}"; echo $?)
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT="${SA}" -- logs 'severity>=ERROR'
check "set: logs reads as the viewer"                          $(grep -q "logging read .* | imp=${SA}" "${LOG}"; echo $?)

# (c) Set, but impersonation not in effect: refuse before any read.
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT="${SA}" STUB_PROPERTY= -- doc users/u1
check "not in effect: exits non-zero"                          $(( rc == 0 ))
check "not in effect: no Firestore read"                       $(grep -q '^curl' "${LOG}"; echo $(( $? == 0 )))
run IN_TOOLBOX=1 IMPERSONATE_SA="${SA}" -- logs 'severity>=ERROR'
check "variable not forwarded: exits non-zero"                 $(( rc == 0 ))
check "variable not forwarded: no log read"                    $(grep -q 'logging read' "${LOG}"; echo $(( $? == 0 )))

# (d) On the host: the toolbox run gets the variables only when set.
run -- doc users/u1
check "host, unset: docker gets no impersonation variable"     $(grep -q 'IMPERSONATE' "${LOG}"; echo $(( $? == 0 )))
run IMPERSONATE_SA="${SA}" -- doc users/u1
check "host, set: docker gets CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT" $(grep -q -- "-e CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT=${SA}" "${LOG}"; echo $?)
check "host, set: docker gets IMPERSONATE_SA"                  $(grep -q -- "-e IMPERSONATE_SA=${SA}" "${LOG}"; echo $?)

echo "inspect: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
