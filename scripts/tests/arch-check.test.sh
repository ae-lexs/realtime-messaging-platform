#!/usr/bin/env bash
# Tests for scripts/arch-check.sh (#112). Offline: a stub `docker` on PATH
# stands in for the arch-go container. It writes the fixture log named by
# STUB_FIXTURE and the exit code STUB_RC into the directory the script mounts
# at /out, as the real container does. Fixtures: scripts/tests/fixtures/arch-check/
# (clean.log is arch-go v1.7.0's real output on main; the others derive from it).
# Usage: scripts/tests/arch-check.test.sh (run by the repo's make target for script tests)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
FX="${HERE}/tests/fixtures/arch-check"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT
mkdir -p "${T}/bin"

# The stub: finds the "-v <dir>:/out" mount and writes arch-go.log and rc there.
# STUB_NO_OUTPUT=1 writes nothing (a container that left no output).
cat >"${T}/bin/docker" <<'STUB'
#!/usr/bin/env bash
out=""
prev=""
for a in "$@"; do
  if [[ "${prev}" == "-v" && "${a}" == *":/out" ]]; then out="${a%:/out}"; fi
  prev="${a}"
done
[[ -n "${out}" ]] || { echo "stub docker: no /out mount" >&2; exit 99; }
[[ "${STUB_NO_OUTPUT:-0}" == 1 ]] && exit 0
cat "${STUB_FIXTURE}" >"${out}/arch-go.log"
echo "${STUB_RC}" >"${out}/rc"
STUB
chmod +x "${T}/bin/docker"

pass=0; fail=0
run_case() { # name expected-exit expected-text fixture rc
  local name="$1" want="$2" text="$3"
  out="$(PATH="${T}/bin:${PATH}" STUB_FIXTURE="$4" STUB_RC="$5" "${HERE}/arch-check.sh" 2>&1)"; rc=$?
  if [[ ${rc} -eq ${want} ]] && grep -qF -- "${text}" <<<"${out}"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %-58s want=%s got=%s\n' "${s}" "${name}" "${want}" "${rc}"
  [[ ${s} == PASS ]] || tail -5 <<<"${out}" | sed 's/^/       /'
}

run_case "clean: 8 rules, each with packages, passes"           0 "arch-check: PASS (8 rules)" "${FX}/clean.log" 0
run_case "a rule matching no package is refused, pattern named" 2 "'**.internal.evnets.**' matches no package" "${FX}/no-package.log" 0
run_case "rule lines fewer than Total Rules is refused"         2 "7 rule line(s) in arch-go's report, but Total Rules is 8" "${FX}/missing-rule-line.log" 0
run_case "a failing rule fails (exit 1)"                        1 "arch-check: FAILED, a layer rule is broken" "${FX}/failing.log" 1
run_case "colour codes in the report are ignored"               0 "arch-check: PASS (8 rules)" "${FX}/coloured.log" 0

# The count guard (#87) still refuses a wrong count, before the package check.
sed 's/^Total Rules:[[:space:]]*8/Total Rules: \t7/' "${FX}/clean.log" >"${T}/seven.log"
run_case "a rule count other than 8 is still refused"           2 "arch-go ran 7 rules, expected 8" "${T}/seven.log" 0
printf 'Running arch-go command\n' >"${T}/no-total.log"
run_case "no Total Rules line is refused"                       2 "no 'Total Rules' line" "${T}/no-total.log" 0
out="$(PATH="${T}/bin:${PATH}" STUB_NO_OUTPUT=1 "${HERE}/arch-check.sh" 2>&1)"; rc=$?
if [[ ${rc} -eq 2 ]] && grep -qF "arch-go left no output" <<<"${out}"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
printf '%-4s %-58s want=2 got=%s\n' "${s}" "a container that left no output is refused" "${rc}"


# A tool that errors is a refusal, never a pass (#112 review F1; K1, K3): a shim
# for grep, awk or sed that exits 2, first on PATH beside the stub docker. A
# rule matching no package must still be refused, and a clean report must not
# pass when its parse failed.
for tool in grep awk sed; do
  mkdir -p "${T}/shim-${tool}"
  printf '#!/usr/bin/env bash\necho "shim %s: forced error" >&2\nexit 2\n' "${tool}" >"${T}/shim-${tool}/${tool}"
  chmod +x "${T}/shim-${tool}/${tool}"
done
run_shim() { # name tool expected-exit expected-text fixture
  local name="$1" tool="$2" want="$3" text="$4"
  out="$(PATH="${T}/shim-${tool}:${T}/bin:${PATH}" STUB_FIXTURE="$5" STUB_RC=0 "${HERE}/arch-check.sh" 2>&1)"; rc=$?
  if [[ ${rc} -eq ${want} ]] && grep -qF -- "${text}" <<<"${out}"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %-58s want=%s got=%s\n' "${s}" "${name}" "${want}" "${rc}"
  [[ ${s} == PASS ]] || tail -5 <<<"${out}" | sed 's/^/       /'
}
run_shim "a failing grep can't hide a rule matching no package" grep 2 "'**.internal.evnets.**' matches no package" "${FX}/no-package.log"
run_shim "a failing awk is refused, the error named"            awk  2 "arch-check: FAILED CLOSED, could not read arch-go's report (exit 2)" "${FX}/clean.log"
run_shim "a failing sed is refused, the error named"            sed  2 "arch-check: FAILED CLOSED, could not read arch-go's report (exit 2)" "${FX}/clean.log"

echo "arch-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
