#!/usr/bin/env bash
# Tests for scripts/lib/versions.sh (#113), against the pin check's committed
# fixtures: a value is read; a missing file, a name with no line, a line in
# another shape, a name defined twice (review F2) and a value that would run
# a command if sourced each refuse
# with status 2 (K1). No temp path is made.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=scripts/lib/versions.sh
. "${SCRIPT_DIR}/../lib/versions.sh" || exit 2
FIX="${SCRIPT_DIR}/fixtures/pin-check"
pass=0
fail=0

# expect NAME FILE KEY STATUS PATTERN: version FILE KEY returns STATUS and its
# output (stdout and stderr) matches PATTERN.
expect() {
  local name=$1 file=$2 key=$3 want=$4 pattern=$5 out rc=0
  out="$(version "${file}" "${key}" 2>&1)" || rc=$?
  if [[ ${rc} -eq ${want} ]] && grep -q -E -- "${pattern}" <<<"${out}"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL ${name}: status ${rc} (want ${want}), output: ${out}" >&2
  fi
}

expect "a pinned value is read" "${FIX}/pass/versions.env" BUF_VERSION 0 '^v1\.76\.0$'
expect "a missing file refuses" "${FIX}/missing-versions/versions.env" BUF_VERSION 2 "FAILED CLOSED. can't read"
expect "a name with no line refuses" "${FIX}/pass/versions.env" AIR_VERSION 2 'FAILED CLOSED. no AIR_VERSION=<version> line'
expect "a line in another shape refuses" "${FIX}/bad-versions/versions.env" AIR_VERSION 2 'FAILED CLOSED. no AIR_VERSION=<version> line'
expect "a value that would run a command refuses" "${FIX}/unsafe-versions/versions.env" BUF_VERSION 2 'FAILED CLOSED. no BUF_VERSION=<version> line'
expect "a name defined twice refuses" "${FIX}/duplicate-name/versions.env" BUF_VERSION 2 'FAILED CLOSED. BUF_VERSION is defined twice in'
expect "a folder in place of the file refuses" "${FIX}/pass" BUF_VERSION 2 "FAILED CLOSED. can't read"

echo "versions: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
