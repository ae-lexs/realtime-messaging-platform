#!/usr/bin/env bash
# Tests for scripts/assignee-check.sh. Each case is an assignee list (the JSON
# array GitHub gives as pull_request.assignees, or `gh pr view --json assignees
# --jq .assignees`) that the check must pass or fail.
# Usage: scripts/tests/assignee-check.test.sh (run by `make script-test` and the assignee-check CI job)
set -uo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
FX="${HERE}/tests/fixtures/assignee"
tmp_dir T
trap 'rm -rf "${T}"' EXIT

pass=0; fail=0
record() { # name ok output
  if [[ $2 == ok ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %s\n' "${s}" "$1"
  [[ ${s} == PASS ]] || sed 's/^/       /' <<<"$3"
}
check_file() { # name expected-exit expected-text file
  out="$("${HERE}/assignee-check.sh" "$4" 2>&1)"; rc=$?
  if [[ ${rc} -eq $2 ]] && grep -qF -- "$3" <<<"${out}"; then r=ok; else r="rc=${rc}"; fi
  record "$1 (want $2)" "${r}" "${out}"
}
run_case() { # name expected-exit expected-text json
  printf '%s' "$4" >"${T}/assignees.json"
  check_file "$1" "$2" "$3" "${T}/assignees.json"
}

# Real payloads: the REST pull object's assignees, the same user objects the pull_request event carries.
check_file "PR #101, assigned"                  0 "assignee-check: PASS (ae-lexs)" "${FX}/pr-101-assignees.json"
check_file "PR #99, merged unassigned"          1 "has no assignee" "${FX}/pr-99-assignees.json"

run_case "one assignee"                         0 "assignee-check: PASS (ae-lexs)" '[{"login":"ae-lexs"}]'
run_case "two assignees"                        0 "assignee-check: PASS (ae-lexs, octocat)" '[{"login":"ae-lexs"},{"login":"octocat"}]'
run_case "empty list"                           1 "has no assignee" '[]'
run_case "the failure names the fix"            1 "gh pr edit <number> --add-assignee <login>" '[]'
run_case "trailing newline is ignored"          0 "assignee-check: PASS" $'[{"login":"ae-lexs"}]\n'
run_case "not JSON fails closed"                2 "not JSON" 'ae-lexs'
run_case "an object, not a list, fails closed"  2 "not a JSON list" '{"login":"ae-lexs"}'
run_case "null fails closed"                    2 "not a JSON list" 'null'
run_case "a bare login string fails closed"     2 "has no login" '["ae-lexs"]'
run_case "an entry without a login fails closed" 2 "has no login" '[{"id":1}]'
run_case "an empty login fails closed"          2 "has no login" '[{"login":""}]'
run_case "empty file fails closed"              2 "not JSON" ''

out="$("${HERE}/assignee-check.sh" "${T}/nope" 2>&1)"; rc=$?
[[ ${rc} -eq 2 ]] && r=ok || r="rc=${rc}"; record "no assignees file (want 2)" "${r}" "${out}"
out="$("${HERE}/assignee-check.sh" 2>&1)"; rc=$?
[[ ${rc} -eq 2 ]] && grep -qF "usage" <<<"${out}" && r=ok || r="rc=${rc}"; record "no argument (want 2)" "${r}" "${out}"

echo "assignee-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
