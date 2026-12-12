#!/usr/bin/env bash
# Tests for scripts/claude-md-check.sh (#155), against the committed fixtures
# in scripts/tests/fixtures/claude-md-check/: a passing file (repo links, an
# anchor on a link, a folder link, an http(s) link not fetched), the size limit
# at and one byte past it, each link that is refused (a missing target, one
# behind an anchor, an absolute path, a .. segment, another scheme, a space, an
# empty target, an anchor alone, a reference-style link), and every way the
# input can be missing, unreadable, empty or hold nothing to check (exit 2,
# K1). The unreadable case copies a fixture into a temp folder from
# scripts/lib/tmp.sh.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CHECK="${SCRIPT_DIR}/../claude-md-check.sh"
FIX="${SCRIPT_DIR}/fixtures/claude-md-check"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'chmod -R u+rwX "${T}" 2>/dev/null; rm -rf "${T}"' EXIT
pass=0
fail=0

# expect NAME ROOT EXIT PATTERN: the check on ROOT exits EXIT and its output
# (stdout and stderr) matches PATTERN.
expect() {
  local name=$1 root=$2 want=$3 pattern=$4 out rc=0
  out="$("${CHECK}" "${root}" 2>&1)" || rc=$?
  if [[ ${rc} -eq ${want} ]] && grep -q -E -- "${pattern}" <<<"${out}"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL ${name}: exit ${rc} (want ${want}), output:" >&2
    printf '%s\n' "${out}" | sed 's/^/  /' >&2
  fi
}

expect "repo links, an anchor, a folder and an http(s) link pass" "${FIX}/pass" 0 'CLAUDE.md [0-9]+ bytes \(limit 1536\), 3 repo link\(s\), 1 http\(s\) link\(s\) not fetched, 0 refused'
expect "exactly the limit passes" "${FIX}/at-limit" 0 'CLAUDE.md 1536 bytes \(limit 1536\), 1 repo link'
expect "one byte over the limit is refused" "${FIX}/too-big" 1 'CLAUDE.md:0: 1537 bytes, over the 1536-byte limit'
expect "a missing target is refused" "${FIX}/missing" 1 'CLAUDE.md:3: docs/gone.md: docs/gone.md does not exist'
expect "a missing target behind an anchor is refused" "${FIX}/missing-anchor" 1 'CLAUDE.md:3: gone.md#part: gone.md does not exist'
expect "an absolute path is refused" "${FIX}/absolute" 1 'CLAUDE.md:3: /etc/hosts: an absolute path'
expect "a .. segment is refused, even to a file that exists" "${FIX}/escape" 1 'CLAUDE.md:3: ../pass/a.md: a \.\. segment leaves the repo root'
expect "another scheme is refused" "${FIX}/scheme" 1 'CLAUDE.md:3: file:///etc/hosts: not a repo path \(a scheme'
expect "a space or angle bracket is refused" "${FIX}/spaced" 1 'CLAUDE.md:3: <a b.md>: not a repo path'
expect "an empty target is refused" "${FIX}/empty-target" 1 'CLAUDE.md:3: an empty link target'
expect "an anchor alone is refused" "${FIX}/anchor-only" 1 'CLAUDE.md:3: #rules: an anchor alone'
expect "a reference-style link is refused" "${FIX}/reference" 1 'CLAUDE.md:5: a reference-style link'
expect "no CLAUDE.md fails closed" "${FIX}/no-claude-md" 2 'FAILED CLOSED\. .*CLAUDE\.md: no such file'
expect "an empty CLAUDE.md fails closed" "${FIX}/empty" 2 'FAILED CLOSED\. .*CLAUDE\.md is empty'
expect "no link to a repo path fails closed" "${FIX}/no-links" 2 'FAILED CLOSED\. .*links to no repo path'
expect "ROOT not a folder fails closed" "${FIX}/pass/a.md" 2 'FAILED CLOSED\. ROOT .* is not a folder'

# Unreadable: a copy of the passing fixture with CLAUDE.md mode 000. Root reads
# it anyway, so the case is skipped there and says so.
if [[ "$(id -u)" -eq 0 ]]; then
  echo "claude-md-check: SKIP unreadable CLAUDE.md (running as root reads mode 000)"
else
  cp -R "${FIX}/pass/." "${T}/" || { echo "FAIL copying the pass fixture" >&2; exit 1; }
  chmod 000 "${T}/CLAUDE.md" || { echo "FAIL chmod 000" >&2; exit 1; }
  expect "an unreadable CLAUDE.md fails closed" "${T}" 2 "FAILED CLOSED\. can't read .*CLAUDE\.md"
fi

# Usage: a second argument.
rc=0; "${CHECK}" a b >/dev/null 2>&1 || rc=$?
if [[ ${rc} -eq 2 ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL two arguments: exit ${rc} (want 2)" >&2; fi

echo "claude-md-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
