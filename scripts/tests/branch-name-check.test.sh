#!/usr/bin/env bash
# Tests for scripts/branch-name-check.sh, against the repo's own CONTRIBUTING.md
# Types table. Each case is a branch name the check must pass or fail.
# Usage: scripts/tests/branch-name-check.test.sh (run by `make script-test` and the branch-name-check CI job)
set -uo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
ROOT="$(cd "${HERE}/.." && pwd -P)"
FX="${HERE}/tests/fixtures/branch-name"
tmp_dir T
trap 'rm -rf "${T}"' EXIT

pass=0; fail=0
record() { # name ok output
  if [[ $2 == ok ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %s\n' "${s}" "$1"
  [[ ${s} == PASS ]] || sed 's/^/       /' <<<"$3"
}
run_case() { # name expected-exit expected-text branch
  out="$(cd "${ROOT}" && "${HERE}/branch-name-check.sh" "$4" 2>&1)"; rc=$?
  if [[ ${rc} -eq $2 ]] && grep -qF -- "$3" <<<"${out}"; then r=ok; else r="rc=${rc}"; fi
  record "$1 (want $2)" "${r}" "${out}"
}

slug40="$(printf 'a%.0s' {1..40})"
slug41="$(printf 'a%.0s' {1..41})"

run_case "this item's branch"                  0 "branch-name-check: PASS" "ci/83-branch-name-check"
run_case "shortest valid"                      0 "branch-name-check: PASS" "feat/1-a"
run_case "several slug words"                  0 "branch-name-check: PASS" "docs/120-x-y-z"
run_case "digits in the slug"                  0 "branch-name-check: PASS" "fix/7-m1-3-chat-store"
run_case "slug of 40 characters"               0 "branch-name-check: PASS" "test/9-${slug40}"
run_case "factory work/<N> name"               1 "unknown type 'work'" "work/84"
run_case "unknown type lists the types"        1 "types: feat, fix, refactor, docs, test, chore, perf, ci" "wip/83-x"
run_case "old <type>/<slug> name"              1 "not <type>/<issue>-<slug>" "feat/m1.3-chat-store"
run_case "no slug"                             1 "not <type>/<issue>-<slug>" "ci/83"
run_case "no slug after the hyphen"            1 "not <type>/<issue>-<slug>" "ci/83-"
run_case "issue with a leading zero"           1 "not <type>/<issue>-<slug>" "ci/083-x"
run_case "issue zero"                          1 "not <type>/<issue>-<slug>" "ci/0-x"
run_case "uppercase type"                      1 "not <type>/<issue>-<slug>" "Feat/83-x"
run_case "uppercase slug"                      1 "not <type>/<issue>-<slug>" "feat/83-Branch"
run_case "double hyphen"                       1 "not <type>/<issue>-<slug>" "feat/83-a--b"
run_case "trailing hyphen"                     1 "not <type>/<issue>-<slug>" "feat/83-a-"
run_case "underscore"                          1 "not <type>/<issue>-<slug>" "feat/83-a_b"
run_case "a second slash"                      1 "not <type>/<issue>-<slug>" "feat/83-a/b"
run_case "slug of 41 characters"               1 "slug is 41 characters" "test/9-${slug41}"
run_case "the render command is printed"       1 "scripts/repo-standards.sh branch-name" "work/84"
run_case "empty name"                          2 "usage" ""

# The check reads CONTRIBUTING.md: a copy without the ci row fails a ci branch; a copy without the table fails closed.
sed '/^| `ci` | CI workflows/d' "${ROOT}/CONTRIBUTING.md" >"${T}/no-ci.md"
out="$(BRANCH_NAME_RULES="${T}/no-ci.md" "${HERE}/branch-name-check.sh" "ci/83-x" 2>&1)"; rc=$?
[[ ${rc} -eq 1 ]] && grep -qF "unknown type 'ci'" <<<"${out}" && r=ok || r="rc=${rc}"; record "types come from CONTRIBUTING.md (want 1)" "${r}" "${out}"
printf '# nothing\n' >"${T}/empty.md"
out="$(BRANCH_NAME_RULES="${T}/empty.md" "${HERE}/branch-name-check.sh" "ci/83-x" 2>&1)"; rc=$?
[[ ${rc} -eq 2 ]] && grep -qF "no Types table" <<<"${out}" && r=ok || r="rc=${rc}"; record "rules without the table fail closed (want 2)" "${r}" "${out}"

# CI passes the head ref to make through the environment, which make does not
# expand; a value given on make's command line would be (#83). A ref like this
# one is a legal git branch name, so it must reach the check as text.
out="$(cd "${ROOT}" && BRANCH="a\$(shell touch ${T}/pwned)" make --no-print-directory branch-name-check 2>&1)"; rc=$?
[[ ! -e "${T}/pwned" ]] && grep -qF "'a\$(shell touch" <<<"${out}" && r=ok || r="rc=${rc}, expanded"; record "make target: BRANCH from the environment is not expanded" "${r}" "${out}"

# Every PR head ref from #1 to #93 fails with exit 1: none used <type>/<issue>-<slug> (#83 context E2).
wrong=""; n=0
while IFS= read -r b; do
  n=$((n+1))
  "${HERE}/branch-name-check.sh" "${b}" >/dev/null 2>&1; rc=$?
  [[ ${rc} -eq 1 ]] || wrong="${wrong} ${b}(rc=${rc})"
done <"${FX}/past-branches-1-93.txt"
[[ ${n} -gt 0 && -z "${wrong}" ]] && r=ok || r="n=${n}${wrong}"; record "past head refs: every one fails (want 1 each)" "${r}" "${wrong}"

echo "branch-name-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
