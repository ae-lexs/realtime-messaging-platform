#!/usr/bin/env bash
# Tests for scripts/pr-body-check.sh. Each case is a PR body fixture in
# scripts/tests/fixtures/pr-body/ that the check must pass or fail, checked
# against the repo's own .github/pull_request_template.md.
# Usage: scripts/tests/pr-body-check.test.sh (run by `make script-test` and the pr-body-check CI job)
set -uo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
ROOT="$(cd "${HERE}/.." && pwd -P)"
FX="${HERE}/tests/fixtures/pr-body"
tmp_dir T
trap 'rm -rf "${T}"' EXIT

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
run_case "claim item with no link, its line named"      1 "line 11: claim item has no link" "${FX}/unlinked-claim.md"
run_case "an unlinked Trade-offs item fails (#109)"     1 "line 15: claim item has no link (## Trade-offs)" "${FX}/unlinked-trade-off.md"
run_case "a SHA in backticks is not a link"              1 "claim item has no link" "${FX}/backticked-sha.md"
run_case "a bare #N is a link"                           0 "pr-body-check: PASS" "${FX}/issue-ref-only.md"
run_case "an escape needs a reason"                      1 "claim item has no link" "${FX}/empty-reason-escape.md"
run_case "empty section"                                 1 "empty section: ## Why" "${FX}/empty-section.md"
run_case "section with only the template's comment"      1 "empty section: ## Why" "${FX}/placeholder-only.md"
run_case "items inside HTML comments are ignored"        0 "pr-body-check: PASS" "${FX}/commented-item.md"
run_case "PR #79 body (four headings) fails"             1 "missing heading: ## Rollout and verification" "${FX}/pr79.md"
run_case "the unfilled template fails"                   1 "empty section: ## Rollout and verification" "${ROOT}/.github/pull_request_template.md"
# Review attempt 1 (I1-I3, N1-N3): link forms, escapes, encodings, the filled template.
perl -0pe 's/<!--.*?-->/- Filled: [source](https:\/\/example.invalid\/spec)/gs' "${ROOT}/.github/pull_request_template.md" >"${T}/filled.md"
run_case "the template, every prompt filled, passes"      0 "pr-body-check: PASS" "${T}/filled.md"
variant() { # name text: good.md with the "Red first" item replaced by text
  ITEM="$2" perl -pe 's{^- Red first: .*$}{- $ENV{ITEM}}' "${FX}/good.md" >"${T}/$1.md"
}
variant paren-url  'CI run (https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/1).'
run_case "a bare URL in parentheses is a link"            0 "pr-body-check: PASS" "${T}/paren-url.md"
variant rel-link   'See [the doc](docs/adr/ADR-001.md).'
run_case "a relative markdown link is a link"             0 "pr-body-check: PASS" "${T}/rel-link.md"
variant at-sha     'Base is ae-lexs/realtime-messaging-platform@c5f67a5.'
run_case "owner/repo@sha is a link"                       0 "pr-body-check: PASS" "${T}/at-sha.md"
variant repo-ref   'Tracked in ae-lexs/ai-software-factory#76.'
run_case "owner/repo#N is a link"                         0 "pr-body-check: PASS" "${T}/repo-ref.md"
variant fragment   'See page#12 and `#84` in code.'
run_case "a URL-like fragment or #N in backticks is not"  1 "claim item has no link" "${T}/fragment.md"
variant empty-link 'See [nothing]().'
run_case "an empty link target is not a link"             1 "claim item has no link" "${T}/empty-link.md"
variant esc-case   'Ran by hand (No link: a local run)'
run_case "the escape ignores case"                        0 "2 '(no link: …)' escape" "${T}/esc-case.md"
variant esc-paren  'Ran by hand (no link: a local (docker) run).'
run_case "an escape reason may hold parentheses"          0 "2 '(no link: …)' escape" "${T}/esc-paren.md"
printf '\xef\xbb\xbf' >"${T}/bom.md"; cat "${FX}/good.md" >>"${T}/bom.md"
run_case "a UTF-8 BOM is ignored"                         0 "pr-body-check: PASS" "${T}/bom.md"
{ cat "${FX}/good.md"; printf '\xff\xfe\n'; } >"${T}/latin.md"
run_case "a body that is not UTF-8 fails closed"          2 "not UTF-8" "${T}/latin.md"
run_case "no body file"                                  2 "usage" "${T}/nope.md"
out="$(cd "${ROOT}" && PR_TEMPLATE="${T}/none.md" "${HERE}/pr-body-check.sh" "${FX}/good.md" 2>&1)"; rc=$?
if [[ ${rc} -eq 2 ]] && grep -qF "template" <<<"${out}"; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
printf '%-4s %-52s want=2 got=%s\n' "${s}" "missing template fails closed" "${rc}"

echo "pr-body-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
