#!/usr/bin/env bash
# shared-from: ae-lexs/ai-software-factory@668d37f2ded8c37d7f787db0271e00ab83fd72f3 scripts/tests/gitleaks-scan.test.sh
# Tests for the guards in scripts/gitleaks-scan.sh history (make scan and CI).
# A stub `docker` on PATH stands in for the gitleaks container and prints the
# log line each case needs, so the guards are tested without a real scan.
# Each case runs in a fixture repo of 3 commits; no repo's hooks are touched.
# Usage: scripts/tests/gitleaks-scan.test.sh (run by the repo's make target for script tests)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT

# The stub: prints $STUB_OUT, exits $STUB_RC (as `docker run gitleaks` would).
mkdir -p "${T}/bin"
cat >"${T}/bin/docker" <<'STUB'
#!/usr/bin/env bash
printf '%b\n' "${STUB_OUT:-}"
exit "${STUB_RC:-0}"
STUB
chmod +x "${T}/bin/docker"

# The fixture: 3 commits.
g() { git -C "$1" -c user.name=fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false "${@:2}"; }
git init -q -b main "${T}/repo"
for i in 1 2 3; do echo "${i}" >"${T}/repo/f"; g "${T}/repo" add f; g "${T}/repo" commit -q -m "c${i}"; done
# A shallow clone of it: 1 commit, which git and gitleaks would agree on.
git clone -q --depth 1 "file://${T}/repo" "${T}/shallow"

pass=0; fail=0
run_case() { # name expected-exit dir stub-out stub-rc
  local name="$1" want="$2" dir="$3"
  out="$(cd "${dir}" && PATH="${T}/bin:${PATH}" STUB_OUT="$4" STUB_RC="$5" "${HERE}/gitleaks-scan.sh" history 2>&1)"; rc=$?
  if [[ ${rc} -eq ${want} ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %-46s want=%s got=%s\n' "${s}" "${name}" "${want}" "${rc}"
  [[ ${s} == PASS ]] || sed 's/^/       /' <<<"${out}"
}

ok='1:00AM INF 3 commits scanned.\n1:00AM INF no leaks found'
run_case "all 3 commits scanned"                      0 "${T}/repo"    "${ok}" 0
run_case "fewer commits scanned than exist (1 of 3)"  1 "${T}/repo"    '1:00AM INF 1 commits scanned.\n1:00AM INF no leaks found' 0
run_case "no commit count logged (0 of 3)"            1 "${T}/repo"    '1:00AM INF no leaks found' 0
run_case "0 commits scanned (the worktree bug's log)" 1 "${T}/repo"    '1:00AM INF 0 commits scanned.\n1:00AM INF scanned ~0 bytes' 0
run_case "gitleaks logged an error"                   1 "${T}/repo"    "1:00AM ERR not a git repository\n${ok}" 0
run_case "gitleaks found a leak"                      1 "${T}/repo"    '1:00AM WRN leaks found: 1' 1
run_case "shallow clone, counts agree (1 of 1)"       1 "${T}/shallow" '1:00AM INF 1 commits scanned.\n1:00AM INF no leaks found' 0

echo "gitleaks-scan: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
