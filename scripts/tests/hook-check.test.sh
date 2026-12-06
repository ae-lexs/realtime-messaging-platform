#!/usr/bin/env bash
# shared-from: ae-lexs/ai-software-factory@668d37f2ded8c37d7f787db0271e00ab83fd72f3 scripts/tests/hook-check.test.sh
# Tests for scripts/hook-check.sh. Each case is a fixture: an "origin" whose
# main gains a new hook, and a clone with a branch cut before or after it.
# The fixtures have no hooks of their own; no real repo's hooks are touched.
# Usage: scripts/tests/hook-check.test.sh (run by the repo's make target for script tests)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT
g() { git -C "$1" -c user.name=fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false -c advice.ignoredHook=false "${@:2}"; }
commit() { g "$1" add -A; g "$1" commit -q -m "$2"; }

# origin: main with hook v1
git init -q -b main "${T}/up"
mkdir -p "${T}/up/.githooks" "${T}/up/scripts"
echo 'v1' >"${T}/up/.githooks/pre-commit"; echo 'scan v1' >"${T}/up/scripts/gitleaks-scan.sh"; echo a >"${T}/up/app"
commit "${T}/up" "hook v1"

# clone: branch "old" cut from main at v1, with its own app change
git clone -q "${T}/up" "${T}/w"
g "${T}/w" config core.hooksPath .githooks
g "${T}/w" switch -q -c old; echo b >"${T}/w/app"; commit "${T}/w" "app change"

pass=0; fail=0
run_case() { # name expected-exit expected-text args...
  local name="$1" want="$2" text="$3"; shift 3
  out="$(cd "${T}/w" && "${HERE}/hook-check.sh" "$@" 2>&1)"; rc=$?
  if [[ ${rc} -eq ${want} ]] && grep -q -- "${text}" <<<"${out}"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %-48s want=%s got=%s\n' "${s}" "${name}" "${want}" "${rc}"
  [[ ${s} == PASS ]] || sed 's/^/       /' <<<"${out}"
}

run_case "branch matches main's hook"               0 "matches origin/main" --strict

# main gains hook v2 (the scan script changes); the clone fetches it
echo 'scan v2' >"${T}/up/scripts/gitleaks-scan.sh"; commit "${T}/up" "hook v2"
g "${T}/w" fetch -q origin
run_case "stale: main changed the hook after the fork" 1 "runs an old hook" --strict
run_case "stale, default mode only warns"           0 "runs an old hook"

# a branch cut after v2 is current
g "${T}/w" switch -q -c new origin/main
run_case "branch cut from the new main"             0 "matches origin/main" --strict

# a branch that changes the hook itself, while main also did
g "${T}/w" switch -q old; echo 'v1-local' >"${T}/w/.githooks/pre-commit"; commit "${T}/w" "local hook edit"
run_case "both changed the hook since the fork"     1 "both changed" --strict

run_case "main ref missing (not fetched)"           1 "not found" --strict origin/nope
g "${T}/w" config --unset core.hooksPath
g "${T}/w" switch -q new
run_case "hooks not enabled"                        1 "not enabled" --strict

echo "hook-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
