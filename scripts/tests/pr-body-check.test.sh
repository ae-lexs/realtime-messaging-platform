#!/usr/bin/env bash
# Tests for scripts/pr-body-check.sh. Each case is a PR body fixture in
# scripts/tests/fixtures/pr-body/ that the check must pass or fail, checked
# against the repo's own .github/pull_request_template.md.
# Usage: scripts/tests/pr-body-check.test.sh (run by `make script-test` and the pr-body-check CI job)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
ROOT="$(cd "${HERE}/.." && pwd -P)"
FX="${HERE}/tests/fixtures/pr-body"
T="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "${T}"' EXIT

pass=0; fail=0
run_case() { # name expected-exit expected-text body-file
  local name="$1" want="$2" text="$3" body="$4"
  out="$(cd "${ROOT}" && "${HERE}/pr-body-check.sh" "${body}" 2>&1)"; rc=$?
  if [[ ${rc} -eq ${want} ]] && grep -qF -- "${text}" <<<"${out}"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %-52s want=%s got=%s\n' "${s}" "${name}" "${want}" "${rc}"
  [[ ${s} == PASS ]] || sed 's/^/       /' <<<"${out}"
}

run_case "good body passes, escape counted"              0 "1 '(no link: …)' escape" "${FX}/good.md"
sed 's/$/\r/' "${FX}/good.md" >"${T}/good-crlf.md"
run_case "CRLF line endings (web editor) pass"           0 "pr-body-check: PASS" "${T}/good-crlf.md"
run_case "missing What"                                  1 "missing heading: ## What" "${FX}/missing-what.md"
run_case "missing Why"                                   1 "missing heading: ## Why" "${FX}/missing-why.md"
run_case "missing How Tested"                            1 "missing heading: ## How Tested" "${FX}/missing-how-tested.md"
run_case "missing Trade-offs"                            1 "missing heading: ## Trade-offs" "${FX}/missing-trade-offs.md"
run_case "missing Rollout and verification"              1 "missing heading: ## Rollout and verification" "${FX}/missing-rollout.md"
run_case "headings out of order"                         1 "out of order" "${FX}/out-of-order.md"
run_case "a heading inside a code fence doesn't count"   1 "missing heading: ## Why" "${FX}/fenced-heading.md"
run_case "claim item with no link"                       1 "claim item has no link" "${FX}/unlinked-claim.md"
run_case "a SHA in backticks is not a link"              1 "claim item has no link" "${FX}/backticked-sha.md"
run_case "a bare #N is not a link"                       1 "claim item has no link" "${FX}/issue-ref-only.md"
run_case "an escape needs a reason"                      1 "claim item has no link" "${FX}/empty-reason-escape.md"
run_case "empty section"                                 1 "empty section: ## Why" "${FX}/empty-section.md"
run_case "section with only the template's comment"      1 "empty section: ## Why" "${FX}/placeholder-only.md"
run_case "items inside HTML comments are ignored"        0 "pr-body-check: PASS" "${FX}/commented-item.md"
run_case "PR #79 body (four headings) fails"             1 "missing heading: ## Rollout and verification" "${FX}/pr79.md"
run_case "the unfilled template fails"                   1 "empty section: ## Rollout and verification" "${ROOT}/.github/pull_request_template.md"
run_case "no body file"                                  2 "usage" "${T}/nope.md"
out="$(cd "${ROOT}" && PR_TEMPLATE="${T}/none.md" "${HERE}/pr-body-check.sh" "${FX}/good.md" 2>&1)"; rc=$?
if [[ ${rc} -eq 2 ]] && grep -qF "template" <<<"${out}"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
printf '%-4s %-52s want=2 got=%s\n' "${s}" "missing template fails closed" "${rc}"

echo "pr-body-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
