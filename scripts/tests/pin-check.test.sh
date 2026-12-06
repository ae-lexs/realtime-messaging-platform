#!/usr/bin/env bash
# Tests for scripts/pin-check.sh (#113), against the committed fixtures in
# scripts/tests/fixtures/pin-check/: a pinned set (a Dockerfile and a workflow
# installing through versions.env names, a comment naming @latest that isn't
# read), each way an install can float (@latest, no version, a literal
# version, a name not in versions.env, stable.txt), and every way versions.env
# or the folders can be missing, empty or in an unexpected shape (each must
# refuse with exit 2, K1), an install after a quoted ` #` on the same line
# (review F1), and a name defined twice (review F2). No temp path is made.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CHECK="${SCRIPT_DIR}/../pin-check.sh"
FIX="${SCRIPT_DIR}/fixtures/pin-check"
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

expect "every install pinned through versions.env passes" pass 0 'pin-check: 2 file\(s\), 0 refused'
expect "@latest is refused" latest 1 'docker/dev.Dockerfile:5: installs @latest'
expect "go install with no version is refused" no-version 1 'docker/dev.Dockerfile:5: go install github.com/air-verse/air has no version'
expect "a literal version is refused" literal 1 'docker/dev.Dockerfile:5: go install github.com/air-verse/air@v1.67.4: a literal version'
expect "a name not in versions.env is refused" unknown-name 1 'docker/dev.Dockerfile:5: .*AIR_VERSION is not in versions.env'
expect "stable.txt is refused" stable 1 'docker/dev.Dockerfile:5: reads a floating release \(stable.txt\)'
expect "@latest after a quoted # is refused" quoted-hash 1 'docker/dev.Dockerfile:4: installs @latest'
expect "a literal version after a quoted # is refused" quoted-hash 1 'docker/dev.Dockerfile:5: go install github.com/go-delve/delve/cmd/dlv@v1.27.2: a literal version'
expect "a name defined twice in versions.env refuses" duplicate-name 2 'FAILED CLOSED. .*versions\.env:4: BUF_VERSION is defined twice \(first on line 2\)'
expect "missing versions.env refuses" missing-versions 2 "FAILED CLOSED. can't read .*versions\.env"
expect "versions.env with no entry refuses" empty-versions 2 'FAILED CLOSED. .*versions\.env: no NAME=value line'
expect "versions.env line in another shape refuses" bad-versions 2 'FAILED CLOSED. .*versions\.env:4: not a NAME=value line'
expect "a versions.env value that would run a command refuses" unsafe-versions 2 'FAILED CLOSED. .*versions\.env:2: not a NAME=value line'
expect "missing docker/ refuses" no-docker 2 'FAILED CLOSED. .*docker: not a folder'
expect "no workflow refuses" no-workflow 2 'FAILED CLOSED. .*workflows: no file to read'

# Usage: a second argument, and a ROOT that isn't a folder.
rc=0; "${CHECK}" a b >/dev/null 2>&1 || rc=$?
if [[ ${rc} -eq 2 ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL two arguments: exit ${rc} (want 2)" >&2; fi
rc=0; "${CHECK}" "${FIX}/pass/versions.env" >/dev/null 2>&1 || rc=$?
if [[ ${rc} -eq 2 ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL ROOT not a folder: exit ${rc} (want 2)" >&2; fi

echo "pin-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
