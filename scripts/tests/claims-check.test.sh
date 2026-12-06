#!/usr/bin/env bash
# Tests for scripts/claims-check.sh (#89), against the committed fixtures in
# scripts/tests/fixtures/claims-check/: a passing set of claims, a claim naming
# no tool, a claim naming a tool that doesn't run, exempt lines, and every way
# the config or docs can be missing, unreadable or in an unexpected shape
# (each must refuse with exit 2, K1). No temp path is made.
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

expect "every claim names a running tool" pass 0 '4 claim\(s\), 0 failing'
expect "a claim naming no tool fails" no-tool 1 'CONTRIBUTING.md:7: names no linter, script or CI job that runs'
expect "a claim naming a tool that doesn't run fails" not-run 1 "CONTRIBUTING.md:7: names go-arch-lint, which doesn't run"
expect "Review-enforced, marked and fenced lines are exempt" exempt 0 '4 claim\(s\), 0 failing'
expect "missing .golangci.yml refuses" missing-config 2 "FAILED CLOSED. can't read .*\.golangci\.yml"
expect "unreadable .golangci.yml refuses" unreadable-config 2 "FAILED CLOSED. can't read .*\.golangci\.yml"
expect "empty .golangci.yml refuses" empty-config 2 'FAILED CLOSED. .*no linter or formatter under enable'
expect ".golangci.yml in an unexpected shape refuses" unexpected-config 2 'FAILED CLOSED. .*unexpected shape'
expect "no workflow refuses" no-workflow 2 'FAILED CLOSED. .*no workflow'
expect "missing .tflint.hcl refuses" missing-tflint 2 "FAILED CLOSED. can't read .*\.tflint\.hcl"
expect "missing docs/standards refuses" missing-docs 2 'FAILED CLOSED. .*docs/standards: not a folder'

# Usage: a second argument, and a ROOT that isn't a folder.
rc=0; "${CHECK}" a b >/dev/null 2>&1 || rc=$?
if [[ ${rc} -eq 2 ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL two arguments: exit ${rc} (want 2)" >&2; fi
rc=0; "${CHECK}" "${FIX}/pass/CONTRIBUTING.md" >/dev/null 2>&1 || rc=$?
if [[ ${rc} -eq 2 ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL ROOT not a folder: exit ${rc} (want 2)" >&2; fi

echo "claims-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
