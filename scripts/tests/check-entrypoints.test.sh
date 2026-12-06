#!/usr/bin/env bash
# Every check is one make target, called the same way by the local hook and CI
# (ported from ae-lexs/ai-software-factory#77, RMP #114). This test reads the
# callers: the pre-commit hook and every CI workflow step must reach the
# secrets scanner through make (`make scan-staged`, `make scan`), never by
# calling scripts/gitleaks-scan.sh directly; the targets run the same script
# with the same mode as before, and the required job name `gitleaks` stays.
# RMP has no pre-push hook, so only the pre-commit hook is run.
# Usage: scripts/tests/check-entrypoints.test.sh
set -uo pipefail
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
ROOT="${HERE}/.."
pass=0; fail=0
result() { # ok name [detail]
  if [[ "$1" -eq 1 ]]; then pass=$((pass+1)); printf 'PASS %s\n' "$2"; else fail=$((fail+1)); printf 'FAIL %s %s\n' "$2" "${3:-}"; fi
}
yes_if() { if "$@"; then echo 1; else echo 0; fi; }

# The make targets: scan (history) and scan-staged (staged), each one recipe line.
recipe() { awk -v t="$1:" '$1 == t { r = 1; next } r && /^\t/ { sub(/^\t/, ""); print; exit } r && !/^\t/ { exit }' "${ROOT}/Makefile"; }
result "$(yes_if [ "$(recipe scan)" == "scripts/gitleaks-scan.sh history" ])" "make scan runs scripts/gitleaks-scan.sh history" "$(recipe scan)"
result "$(yes_if [ "$(recipe scan-staged)" == "scripts/gitleaks-scan.sh staged" ])" "make scan-staged runs scripts/gitleaks-scan.sh staged" "$(recipe scan-staged)"
result "$(yes_if grep -Eq '^\.PHONY:.*[[:space:]]scan-staged([[:space:]]|$)' "${ROOT}/Makefile")" "scan-staged is .PHONY"

# The pre-commit hook: through make, not the script (comments ignored).
hook_code="$(grep -v '^[[:space:]]*#' "${ROOT}/.githooks/pre-commit")"
result "$(yes_if grep -Eq 'make[[:space:]].*scan-staged' <<<"${hook_code}")" "pre-commit calls make scan-staged"
result "$(yes_if [ "$(grep -c 'gitleaks-scan\.sh' <<<"${hook_code}")" -eq 0 ])" "pre-commit does not call gitleaks-scan.sh directly"

# CI: no workflow step calls the scanner script; the gitleaks job runs make scan.
direct=0
for wf in "${ROOT}"/.github/workflows/*.yaml "${ROOT}"/.github/workflows/*.yml; do
  [[ -f "${wf}" ]] || continue
  n="$(grep -v '^[[:space:]]*#' "${wf}" | grep -c 'gitleaks-scan\.sh' || true)"
  direct=$((direct + n))
done
result "$(yes_if [ "${direct}" -eq 0 ])" "no workflow step calls gitleaks-scan.sh directly" "${direct} found"
gl="${ROOT}/.github/workflows/gitleaks.yaml"
result "$(yes_if grep -Eq '^[[:space:]]+run:[[:space:]]+make scan[[:space:]]*$' "${gl}")" "the gitleaks workflow runs make scan"
result "$(yes_if grep -Eq '^[[:space:]]+name:[[:space:]]+gitleaks[[:space:]]*$' "${gl}")" "the required job name gitleaks is unchanged"
result "$(yes_if grep -Eq 'fetch-depth:[[:space:]]+0' "${gl}")" "the gitleaks job still checks out the full history"

# K2 (factory#77 review F1): a hook that runs make must
# not inherit the caller's MAKEFLAGS. Each hook copy runs in a fixture repo whose
# make target fails; with MAKEFLAGS=n (dry run) or =i (ignore errors), and the
# same through GNUMAKEFLAGS, the hook must still fail. The hooks are run as they
# are; only the target they call (the fixture Makefile) is a fixture.
mkfix() { # dir target
  mkdir -p "$1/.githooks" || return 1
  git -C "$1" init -q 2>/dev/null || return 1
  cp "${ROOT}/.githooks/pre-commit" "$1/.githooks/" || return 1
  printf '.PHONY: %s\n%s:\n\t@echo "fixture: %s fails" >&2; exit 1\n' "$2" "$2" "$2" >"$1/Makefile"
}
for hook in pre-commit:scan-staged; do
  h="${hook%%:*}"; tgt="${hook##*:}"; F="${T}/fix-${h}"
  mkfix "${F}" "${tgt}" || { echo "check-entrypoints: cannot build the ${h} fixture" >&2; exit 2; }
  run_hook() { # env-assignment
    (cd "${F}" && env -u MAKEFLAGS -u MFLAGS -u GNUMAKEFLAGS "$1" bash .githooks/pre-commit >/dev/null 2>&1)
  }
  run_hook "K2_BASELINE=1"; rc=$?
  result "$(yes_if [ "${rc}" -ne 0 ])" "${h}: a failing ${tgt} fails the hook" "rc=${rc}"
  for v in MAKEFLAGS=n MAKEFLAGS=i GNUMAKEFLAGS=n GNUMAKEFLAGS=i; do
    run_hook "${v}"; rc=$?
    result "$(yes_if [ "${rc}" -ne 0 ])" "${h}: ${v} in the caller's environment still fails on a failing ${tgt}" "rc=${rc}"
  done
done

echo "check-entrypoints: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
