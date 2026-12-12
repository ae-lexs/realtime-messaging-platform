#!/usr/bin/env bash
# Tests for scripts/claude-md-check.sh (#155), against the committed fixtures
# in scripts/tests/fixtures/claude-md-check/: a passing file (repo links, an
# anchor on a link, a folder link, an http(s) link not fetched), the size limit
# at and one byte past it, each link that is refused (a missing target, one
# behind an anchor, an absolute path, a .. segment, another scheme, a space, an
# angle bracket, a link title, an empty target, an anchor alone, an HTML link,
# a reference-style link at the margin, in a blockquote or indented past three
# spaces, a target that starts on the next line, a Claude Code @ import at a
# line start (the 46-byte @CONTRIBUTING.md case) or mid-line, an HTML <a> or
# <img> whose href or src and = sit on other lines (#157)), the same link
# repeated, and
# every way the input can be missing, unreadable, empty, hold a NUL byte or
# hold nothing to check, and a grep read error (exit 2, K1). The unreadable,
# NUL and grep cases write into a temp folder from scripts/lib/tmp.sh.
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
expect "a space is refused" "${FIX}/spaced" 1 'CLAUDE.md:3: a b.md: not a repo path \(space or angle bracket\)'
expect "an angle-bracket target is refused" "${FIX}/angle" 1 'CLAUDE.md:3: <a.md>: not a repo path \(space or angle bracket\)'
expect "a link title is refused (read as a space)" "${FIX}/title" 1 'CLAUDE.md:3: a.md "A title": not a repo path'
expect "an empty target is refused" "${FIX}/empty-target" 1 'CLAUDE.md:3: an empty link target'
expect "an anchor alone is refused" "${FIX}/anchor-only" 1 'CLAUDE.md:3: #rules: an anchor alone'
expect "a reference-style link is refused" "${FIX}/reference" 1 'CLAUDE.md:5: a reference-style link'
expect "a reference definition in a blockquote is refused" "${FIX}/blockquote-reference" 1 'CLAUDE.md:5: a reference-style link'
expect "a reference definition indented past 3 spaces is refused" "${FIX}/indented-reference" 1 'CLAUDE.md:6: a reference-style link'
expect "a target starting on the next line is refused" "${FIX}/multiline-target" 1 'CLAUDE.md:3: a link target that does not close on its line'
expect "an <angle> target starting on the next line is refused" "${FIX}/multiline-target" 1 'CLAUDE.md:6: a link target that does not close on its line'
expect "an HTML link is refused" "${FIX}/html" 1 'CLAUDE.md:3: an HTML link'
expect "a 46-byte CLAUDE.md importing @CONTRIBUTING.md is refused" "${FIX}/import-big" 1 'CLAUDE.md:5: a Claude Code @ import'
expect "an @ import of a missing file mid-line is refused" "${FIX}/import-missing" 1 'CLAUDE.md:5: a Claude Code @ import'
expect "an inline <a split across lines is refused where it starts" "${FIX}/html-split" 1 'CLAUDE.md:3: an HTML link'
expect "an inline <a split across lines is refused at its bare href" "${FIX}/html-split" 1 'CLAUDE.md:4: an HTML link'
expect "an HTML block <a split across lines is refused where it starts" "${FIX}/html-block" 1 'CLAUDE.md:5: an HTML link'
expect "an HTML block <a split across lines is refused at its bare href" "${FIX}/html-block" 1 'CLAUDE.md:6: an HTML link'
expect "an <img split across lines is refused where it starts" "${FIX}/img-split" 1 'CLAUDE.md:3: an HTML link'
expect "an <img split across lines is refused at its bare src" "${FIX}/img-split" 1 'CLAUDE.md:4: an HTML link'
expect "the same repo link three times passes, each counted" "${FIX}/duplicate" 0 '3 repo link\(s\), 0 http\(s\) link\(s\) not fetched, 0 refused'
expect "the same missing target twice is refused on each line" "${FIX}/duplicate-missing" 1 '1 repo link\(s\), 0 http\(s\) link\(s\) not fetched, 2 refused'
expect "the same missing target twice names its first line" "${FIX}/duplicate-missing" 1 'CLAUDE.md:3: gone.md: gone.md does not exist'
expect "the same missing target twice names its second line" "${FIX}/duplicate-missing" 1 'CLAUDE.md:5: gone.md: gone.md does not exist'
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

# A NUL byte: written here, not committed, so the fixture folder stays text.
mkdir "${T}/nul" || { echo "FAIL mkdir nul" >&2; exit 1; }
printf '# CLAUDE.md\n\nSee [a](a.md)\000.\n' >"${T}/nul/CLAUDE.md" || { echo "FAIL writing the NUL fixture" >&2; exit 1; }
echo a >"${T}/nul/a.md" || { echo "FAIL writing nul/a.md" >&2; exit 1; }
expect "a NUL byte fails closed" "${T}/nul" 2 'FAILED CLOSED\. .*CLAUDE\.md holds a NUL byte'

# A grep read error (exit 2) fails closed at each of the check's five greps
# (reference definitions, open targets, HTML links, @ imports, inline links): a stub grep
# on PATH fails on call N and runs the real grep otherwise; the check itself is
# untouched (K3).
real_grep="$(command -v grep)" || { echo "FAIL no grep" >&2; exit 1; }
mkdir "${T}/bin" || { echo "FAIL mkdir bin" >&2; exit 1; }
cat >"${T}/bin/grep" <<EOF || { echo "FAIL writing the grep stub" >&2; exit 1; }
#!/bin/sh
n=\$(( \$(cat "\${GREP_CALLS}") + 1 )) || exit 3
echo "\${n}" >"\${GREP_CALLS}" || exit 3
[ "\${n}" -eq "\${GREP_FAIL_AT}" ] && exit 2
exec "${real_grep}" "\$@"
EOF
chmod +x "${T}/bin/grep" || { echo "FAIL chmod the grep stub" >&2; exit 1; }
for at in 1 2 3 4 5; do
  echo 0 >"${T}/calls" || { echo "FAIL resetting the call count" >&2; exit 1; }
  rc=0; out="$(GREP_CALLS="${T}/calls" GREP_FAIL_AT="${at}" PATH="${T}/bin:${PATH}" "${CHECK}" "${FIX}/pass" 2>&1)" || rc=$?
  if [[ ${rc} -eq 2 ]] && grep -q "FAILED CLOSED\. can't read" <<<"${out}"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1)); echo "FAIL a grep read error at grep call ${at}: exit ${rc} (want 2), output: ${out}" >&2
  fi
done

# Usage: a second argument.
rc=0; "${CHECK}" a b >/dev/null 2>&1 || rc=$?
if [[ ${rc} -eq 2 ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL two arguments: exit ${rc} (want 2)" >&2; fi

echo "claude-md-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
