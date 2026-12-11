#!/usr/bin/env bash
# Tests for scripts/openapi-check.sh (#140). Offline: a stub `docker` on PATH
# stands in for the generator container. It writes the spec named by STUB_SPEC
# into the directory the script mounts at /out, as the real container does,
# then exits STUB_RC. Each case runs the script from a copy of the repo's
# script, helpers, versions.env and proto config in a temp root, so --write
# never touches this checkout.
# Usage: scripts/tests/openapi-check.test.sh (run by the repo's make target for script tests)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'chmod -R u+w "${T}" 2>/dev/null; rm -rf "${T}"' EXIT
mkdir -p "${T}/bin" "${T}/fx" || exit 2

# The stub: finds the "-v <dir>:/out" mount, records its arguments, writes the
# spec there. STUB_NO_OUTPUT=1 writes nothing.
cat >"${T}/bin/docker" <<'STUB'
#!/usr/bin/env bash
out=""
prev=""
for a in "$@"; do
  if [[ "${prev}" == "-v" && "${a}" == *":/out" ]]; then out="${a%:/out}"; fi
  prev="${a}"
done
[[ -n "${out}" ]] || { echo "stub docker: no /out mount" >&2; exit 99; }
printf '%s\n' "$@" >"${STUB_ARGS}"
if [[ "${STUB_NO_OUTPUT:-0}" != 1 ]]; then cat "${STUB_SPEC}" >"${out}/openapi.swagger.json"; fi
exit "${STUB_RC:-0}"
STUB
chmod +x "${T}/bin/docker"

printf '{\n  "swagger": "2.0",\n  "tags": [{"name": "AuthService"}]\n}\n' >"${T}/fx/committed.json"
printf '{\n  "swagger": "2.0",\n  "tags": [{"name": "AuthService", "description": "x"}]\n}\n' >"${T}/fx/drifted.json"
: >"${T}/fx/empty.json"

# A fresh fake repo root per case: the script, its helpers, versions.env with
# recognisable pins, the OpenAPI template and the committed spec.
n=0
new_root() {
  n=$((n + 1))
  R="${T}/root${n}"
  mkdir -p "${R}/scripts/lib" "${R}/proto" "${R}/api/v1" || exit 2
  cp "${HERE}/openapi-check.sh" "${R}/scripts/" 2>/dev/null || true
  cp "${HERE}/lib/tmp.sh" "${HERE}/lib/versions.sh" "${R}/scripts/lib/" || exit 2
  printf 'BUF_VERSION=v9.8.7\nPROTOC_GEN_OPENAPIV2_VERSION=v6.5.4\n' >"${R}/versions.env"
  printf 'version: v2\n' >"${R}/proto/buf.gen.openapi.yaml"
  cp "${T}/fx/committed.json" "${R}/api/v1/openapi.swagger.json" || exit 2
}

pass=0; fail=0
check() { # name expected-exit expected-text
  local name="$1" want="$2" text="$3" s
  if [[ ${rc} -eq ${want} ]] && grep -qF -- "${text}" <<<"${out}"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %-62s want=%s got=%s\n' "${s}" "${name}" "${want}" "${rc}"
  [[ ${s} == PASS ]] || tail -5 <<<"${out}" | sed 's/^/       /'
}
run() { # spec rc [args...]
  local spec="$1" src="$2"; shift 2
  out="$(PATH="${T}/bin:${PATH}" STUB_ARGS="${T}/args" STUB_SPEC="${spec}" STUB_RC="${src}" bash "${R}/scripts/openapi-check.sh" "$@" 2>&1)"; rc=$?
}

new_root; run "${T}/fx/committed.json" 0
check "generated equals committed: pass"                          0 "openapi-check: PASS"
args_ok=0
grep -qF 'buf@v9.8.7' "${T}/args" && grep -qF 'protoc-gen-openapiv2@v6.5.4' "${T}/args" && args_ok=1
if [[ ${args_ok} -eq 1 ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
printf '%-4s %-62s\n' "${s}" "the container installs the versions.env pins"
dep=0; grep -qF 'dep update' "${T}/args" && dep=1
if [[ ${dep} -eq 0 ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
printf '%-4s %-62s\n' "${s}" "the container never runs buf dep update"

new_root; run "${T}/fx/drifted.json" 0
check "drift fails (exit 1) and names the file"                   1 "api/v1/openapi.swagger.json is out of date"
check "drift prints the diff"                                     1 '"description": "x"'
if cmp -s "${T}/fx/committed.json" "${R}/api/v1/openapi.swagger.json"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
printf '%-4s %-62s\n' "${s}" "the check alone never writes the committed spec"

new_root; run "${T}/fx/drifted.json" 0 --write
check "--write replaces a drifted spec"                           0 "openapi-check: WROTE api/v1/openapi.swagger.json"
if cmp -s "${T}/fx/drifted.json" "${R}/api/v1/openapi.swagger.json"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
printf '%-4s %-62s\n' "${s}" "--write leaves exactly the generated spec"
run "${T}/fx/drifted.json" 0
check "after --write the check passes"                            0 "openapi-check: PASS"

# K3: a failed write is a refusal, never a pass.
new_root; chmod a-w "${R}/api/v1/openapi.swagger.json" "${R}/api/v1"; run "${T}/fx/drifted.json" 0 --write
check "--write that cannot write is refused (exit 2)"             2 "FAILED CLOSED"
chmod u+w "${R}/api/v1" "${R}/api/v1/openapi.swagger.json"

# K1: anything the check cannot read or run is a refusal.
new_root; run "${T}/fx/committed.json" 3
check "the container exits non-zero: refused"                     2 "FAILED CLOSED"
new_root; out="$(PATH="${T}/bin:${PATH}" STUB_ARGS="${T}/args" STUB_NO_OUTPUT=1 STUB_RC=0 bash "${R}/scripts/openapi-check.sh" 2>&1)"; rc=$?
check "the container leaves no spec: refused"                     2 "FAILED CLOSED"
new_root; run "${T}/fx/empty.json" 0
check "the container leaves an empty spec: refused"               2 "FAILED CLOSED"
new_root; rm "${R}/api/v1/openapi.swagger.json"; run "${T}/fx/committed.json" 0
check "no committed spec: refused"                                2 "FAILED CLOSED"
new_root; chmod 000 "${R}/api/v1/openapi.swagger.json"; run "${T}/fx/committed.json" 0
check "an unreadable committed spec: refused"                     2 "FAILED CLOSED, could not compare"
run "${T}/fx/committed.json" 0 --write
check "an unreadable committed spec with --write: refused"        2 "FAILED CLOSED, could not compare"
chmod u+rw "${R}/api/v1/openapi.swagger.json"
new_root; : >"${R}/api/v1/openapi.swagger.json"; run "${T}/fx/committed.json" 0
check "an empty committed spec is drift (exit 1)"                 1 "api/v1/openapi.swagger.json is out of date"

# The compared spec can only come from the generator: the tree is mounted
# read-only and only proto/ is copied in, never api/ (else the committed spec
# could be compared with itself).
new_root; run "${T}/fx/committed.json" 0
ro=0; grep -qxF "${R}:/repo:ro" "${T}/args" && ro=1
if [[ ${ro} -eq 1 ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
printf '%-4s %-62s\n' "${s}" "the tree is mounted read-only at /repo"
api=0; grep -qF '/repo/api' "${T}/args" && api=1
if [[ ${api} -eq 0 ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
printf '%-4s %-62s\n' "${s}" "the container never copies api/ in"

new_root; rm "${R}/proto/buf.gen.openapi.yaml"; run "${T}/fx/committed.json" 0
check "no OpenAPI template: refused"                              2 "FAILED CLOSED"
new_root; printf 'BUF_VERSION=v9.8.7\n' >"${R}/versions.env"; run "${T}/fx/committed.json" 0
check "no PROTOC_GEN_OPENAPIV2_VERSION pin: refused"              2 "FAILED CLOSED"
new_root; printf 'PROTOC_GEN_OPENAPIV2_VERSION=v6.5.4\n' >"${R}/versions.env"; run "${T}/fx/committed.json" 0
check "no BUF_VERSION pin: refused"                               2 "FAILED CLOSED"
new_root; run "${T}/fx/committed.json" 0 --check
check "an unknown argument: refused"                              2 "usage"
new_root; run "${T}/fx/committed.json" 0 --write extra
check "two arguments: refused"                                    2 "usage"

echo "openapi-check.test: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
