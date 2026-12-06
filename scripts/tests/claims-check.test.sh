#!/usr/bin/env bash
# Tests for scripts/claims-check.sh (#89), against the committed fixtures in
# scripts/tests/fixtures/claims-check/: a passing set of claims (backticked CI
# jobs and make targets), a claim naming nothing, a claim naming a tool that
# doesn't run, exempt lines, the bare claims that must fail (a linter, a
# script, a command CI runs, the original `go test -tags=integration`, a job
# name without backticks, a make target no CI job runs or that doesn't exist),
# and every way the Makefile, workflows or docs can be missing, unreadable or
# in an unexpected shape (each must refuse with exit 2, K1). No temp path is made.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CHECK="${SCRIPT_DIR}/../claims-check.sh"
FIX="${SCRIPT_DIR}/fixtures/claims-check"
pass=0
fail=0

# expect NAME FIXTURE EXIT PATTERN: the check on FIXTURE exits EXIT and its
# output (stdout and stderr) matches PATTERN.
expect() {
  local name=$1 fixture=$2 want=$3 pattern=$4 out rc=0
  out="$("${CHECK}" "${FIX}/${fixture}" 2>&1)" || rc=$?
  if [[ ${rc} -eq ${want} ]] && grep -q -E -- "${pattern}" <<<"${out}"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL ${name}: exit ${rc} (want ${want}), output:" >&2
    printf '%s\n' "${out}" | sed 's/^/  /' >&2
  fi
}

expect "every claim names a backticked CI job or make target" pass 0 '4 claim\(s\), 0 failing'
expect "a claim naming nothing fails" no-tool 1 'CONTRIBUTING.md:7: names no CI job or make target in backticks'
expect "a claim naming a tool that doesn't run fails" not-run 1 "CONTRIBUTING.md:7: names go-arch-lint, which doesn't run"
expect "Review-enforced, marked and fenced lines are exempt" exempt 0 '4 claim\(s\), 0 failing'
# The rule (#89 review F2, F3; Alexis, 2026-12-05): only a backticked CI job
# or make target counts. A bare tool or command never does, even one that
# runs somewhere in CI.
expect "the bare-claims fixture fails eight lines" bare 1 '12 claim\(s\), 8 failing'
expect "a bare linter name fails" bare 1 'CONTRIBUTING.md:7: names no CI job or make target in backticks'
expect "a backticked script fails" bare 1 'CONTRIBUTING.md:8: names no CI job or make target in backticks'
expect "the original go test -tags=integration claim fails" bare 1 'CONTRIBUTING.md:9: names no CI job or make target in backticks'
expect "a job name without backticks fails" bare 1 'CONTRIBUTING.md:10: names no CI job or make target in backticks'
expect "a make target no CI job runs fails" bare 1 'CONTRIBUTING.md:11: names `make test-integration`, which no CI job runs'
expect "a make target that doesn't exist fails" bare 1 'CONTRIBUTING.md:12: names `make load`, which is not a make target'
expect "a make target without backticks fails" bare 1 'CONTRIBUTING.md:13: names no CI job or make target in backticks'
expect "a backticked command CI runs fails" bare 1 'CONTRIBUTING.md:14: names no CI job or make target in backticks'
expect "missing Makefile refuses" missing-makefile 2 "FAILED CLOSED. can't read .*Makefile"
expect "unreadable Makefile refuses" unreadable-makefile 2 "FAILED CLOSED. can't read .*Makefile"
expect "Makefile with no target refuses" empty-makefile 2 'FAILED CLOSED. .*Makefile: no target \(unexpected shape\)'
expect "no workflow refuses" no-workflow 2 'FAILED CLOSED. .*no workflow'
expect "missing docs/standards refuses" missing-docs 2 'FAILED CLOSED. .*docs/standards: not a folder'

# Usage: a second argument, and a ROOT that isn't a folder.
rc=0; "${CHECK}" a b >/dev/null 2>&1 || rc=$?
if [[ ${rc} -eq 2 ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL two arguments: exit ${rc} (want 2)" >&2; fi
rc=0; "${CHECK}" "${FIX}/pass/CONTRIBUTING.md" >/dev/null 2>&1 || rc=$?
if [[ ${rc} -eq 2 ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL ROOT not a folder: exit ${rc} (want 2)" >&2; fi

echo "claims-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
