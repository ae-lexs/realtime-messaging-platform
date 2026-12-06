#!/usr/bin/env bash
# Tests for scripts/pr-title-check.sh, against the repo's own CONTRIBUTING.md
# Types and Scopes tables. Each case is a title the check must pass or fail.
# Usage: scripts/tests/pr-title-check.test.sh (run by `make script-test` and the pr-title-check CI job)
set -uo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
ROOT="$(cd "${HERE}/.." && pwd -P)"
FX="${HERE}/tests/fixtures/pr-title"
tmp_dir T
trap 'rm -rf "${T}"' EXIT

pass=0; fail=0
record() { # name ok output
  if [[ $2 == ok ]]; then pass=$((pass+1)); s=PASS; else fail=$((fail+1)); s=FAIL; fi
  printf '%-4s %s\n' "${s}" "$1"
  [[ ${s} == PASS ]] || sed 's/^/       /' <<<"$3"
}
run_case() { # name expected-exit expected-text title
  printf '%s' "$4" >"${T}/title"
  out="$(cd "${ROOT}" && "${HERE}/pr-title-check.sh" "${T}/title" 2>&1)"; rc=$?
  if [[ ${rc} -eq $2 ]] && grep -qF -- "$3" <<<"${out}"; then r=ok; else r="rc=${rc}"; fi
  record "$1 (want $2)" "${r}" "${out}"
}

run_case "type and scope"                     0 "pr-title-check: PASS" "feat(gateway): implement WebSocket connection handler"
run_case "no scope"                           0 "pr-title-check: PASS" "docs: fix a typo"
run_case "breaking change with scope"         0 "pr-title-check: PASS" "feat(proto)!: rename PersistMessage to IngestMessage"
run_case "breaking change without scope"      0 "pr-title-check: PASS" "refactor!: drop the legacy client"
run_case "ci is a type"                       0 "pr-title-check: PASS" "ci: ADR amendment check on every pull request"
run_case "ci is also a scope"                 0 "pr-title-check: PASS" "feat(ci): PR template and a body check on every PR"
run_case "trailing newline is ignored"        0 "pr-title-check: PASS" $'fix(ingest): handle a duplicate sequence\n'
run_case "unknown type"                       1 "unknown type 'feature'" "feature(gateway): add a handler"
run_case "unknown type lists the types"       1 "types: feat, fix, refactor, docs, test, chore, perf, ci" "feature: x"
run_case "unknown scope"                      1 "unknown scope 'gatway'" "feat(gatway): add a handler"
run_case "unknown scope lists the scopes"     1 "scopes: chatmgmt, fanout" "feat(gatway): add a handler"
run_case "a dropped bookkeeping scope fails"  1 "unknown scope 'work'" "docs(work): close-out"
run_case "uppercase type"                     1 "not in the form" "Feat(gateway): x"
run_case "no colon"                           1 "not in the form" "feat(gateway) add a handler"
run_case "no space after the colon"           1 "not in the form" "feat(gateway):add a handler"
run_case "empty description"                  1 "not in the form" "feat(gateway): "
run_case "empty scope"                        1 "not in the form" "feat(): x"
run_case "two lines"                          1 "one line" $'feat: x\nsecond line'
run_case "milestone title (#14)"              1 "not in the form" "M1.1 — Firestore adapter & infra"

# The check reads CONTRIBUTING.md: a copy without the ci row fails a ci title; a copy without the tables fails closed.
sed '/^| `ci` | CI workflows/d' "${ROOT}/CONTRIBUTING.md" >"${T}/no-ci.md"
printf '%s' "ci: x" >"${T}/t"
out="$(PR_TITLE_RULES="${T}/no-ci.md" "${HERE}/pr-title-check.sh" "${T}/t" 2>&1)"; rc=$?
[[ ${rc} -eq 1 ]] && grep -qF "unknown type 'ci'" <<<"${out}" && r=ok || r="rc=${rc}"; record "types come from CONTRIBUTING.md (want 1)" "${r}" "${out}"
printf '# nothing\n' >"${T}/empty.md"
out="$(PR_TITLE_RULES="${T}/empty.md" "${HERE}/pr-title-check.sh" "${T}/t" 2>&1)"; rc=$?
[[ ${rc} -eq 2 ]] && grep -qF "no Types table" <<<"${out}" && r=ok || r="rc=${rc}"; record "rules without tables fail closed (want 2)" "${r}" "${out}"
out="$("${HERE}/pr-title-check.sh" "${T}/nope" 2>&1)"; rc=$?
[[ ${rc} -eq 2 ]] && r=ok || r="rc=${rc}"; record "no title file (want 2)" "${r}" "${out}"

# The last 49 PR titles (#1-#91): exactly these fail. Format: #7 #13 #14. Scopes dropped by
# #82 D1: artifacts (#17 #19 #20 #21), infra (#12), core (#11), work (#39), shared (#49), evidence (#68), plan (#69).
want="7 11 12 13 14 17 19 20 21 39 49 68 69"
got=""
while IFS=$'\t' read -r n title; do
  printf '%s' "${title}" >"${T}/t"
  "${HERE}/pr-title-check.sh" "${T}/t" >/dev/null 2>&1 || got="${got} ${n}"
done <"${FX}/pr-titles-1-91.tsv"
got="$(tr ' ' '\n' <<<"${got}" | sed '/^$/d' | sort -n | tr '\n' ' ' | sed 's/ $//')"
[[ "${got}" == "${want}" ]] && r=ok || r="got: ${got}"; record "past titles: exactly the expected ones fail" "${r}" "want: ${want}"

echo "pr-title-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
