#!/usr/bin/env bash
# CLAUDE.md check (#155). CLAUDE.md is loaded into every Claude Code session,
# so it stays a short entry point: it fails when CLAUDE.md is over LIMIT bytes,
# or when a document it links to doesn't exist. Standard: CONTRIBUTING.md,
# CLAUDE.md.
#
# Usage: scripts/claude-md-check.sh [ROOT]
#   ROOT defaults to the repo root; the test suite passes a fixture folder.
#   `make claude-md-check` runs it; so do ci-local, ci-fast and CI's
#   claims-check job.
#
# Links: every inline Markdown link `[text](target)` is read. An http(s) target
# is counted, not fetched. Any other target must be a repo path: relative, with
# no `..` segment, no scheme and no space; its `#anchor` is dropped and the
# path must exist under ROOT. A reference-style link (`[text]: target`) is
# refused, so every pointer is one the check reads.
#
# Exit 0: pass. Exit 1: over the limit, or a link refused. Exit 2 (fails
# closed): usage, ROOT not a folder, CLAUDE.md missing, unreadable or empty,
# or no link to a repo path at all.
set -euo pipefail

LIMIT=1536
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

closed() { echo "claude-md-check: FAILED CLOSED. $*" >&2; exit 2; }

if [[ $# -gt 1 ]]; then
  echo "claude-md-check: usage: scripts/claude-md-check.sh [ROOT]" >&2
  exit 2
fi
target="${1:-${SCRIPT_DIR}/..}"
[[ -d "${target}" ]] || closed "ROOT ${target} is not a folder"
root="$(cd "${target}" && pwd -P)" || closed "can't resolve ${target}"
file="${root}/CLAUDE.md"

[[ -f "${file}" ]] || closed "${file}: no such file"
[[ -r "${file}" ]] || closed "can't read ${file}"
size="$(wc -c <"${file}" | tr -d ' ')" || closed "can't read ${file}"
[[ "${size}" =~ ^[0-9]+$ ]] || closed "can't read the size of ${file}"
[[ "${size}" -gt 0 ]] || closed "${file} is empty"

refused=0
refuse() { echo "claude-md-check: CLAUDE.md:$1: $2" >&2; refused=$((refused + 1)); }

if [[ "${size}" -gt "${LIMIT}" ]]; then
  refuse 0 "${size} bytes, over the ${LIMIT}-byte limit: move detail to the document it belongs in and point to it"
fi

# Reference-style link definitions: up to three spaces, [label]: target.
rc=0
refs="$(grep -n -E '^ {0,3}\[[^]]+\]:' "${file}")" || rc=$?
[[ ${rc} -le 1 ]] || closed "can't read ${file}"
while IFS= read -r line; do
  [[ -n "${line}" ]] || continue
  refuse "${line%%:*}" "a reference-style link (${line#*:}): write it inline, [text](path)"
done <<<"${refs}"

# Inline links: ](target), one per match, with its line number.
rc=0
links="$(grep -n -o -E '\]\([^)]*\)' "${file}")" || rc=$?
[[ ${rc} -le 1 ]] || closed "can't read ${file}"

repo=0
external=0
while IFS= read -r match; do
  [[ -n "${match}" ]] || continue
  n="${match%%:*}"
  link="${match#*:](}"
  link="${link%)}"
  path="${link%%#*}"
  if [[ -z "${link}" ]]; then
    refuse "${n}" "an empty link target"
  elif [[ "${link}" =~ ^https?:// ]]; then
    external=$((external + 1))
  elif [[ "${link}" == \#* ]]; then
    refuse "${n}" "${link}: an anchor alone points into CLAUDE.md itself, not to a document"
  elif [[ "${link}" =~ [[:space:]] || "${link}" == \<* ]]; then
    refuse "${n}" "${link}: not a repo path (space or angle bracket)"
  elif [[ "${link}" =~ ^[A-Za-z][A-Za-z0-9+.-]*: ]]; then
    refuse "${n}" "${link}: not a repo path (a scheme other than http(s))"
  elif [[ "${link}" == /* ]]; then
    refuse "${n}" "${link}: an absolute path, not a repo path"
  elif [[ "/${path}/" == */../* ]]; then
    refuse "${n}" "${link}: a .. segment leaves the repo root"
  elif [[ ! -e "${root}/${path}" ]]; then
    refuse "${n}" "${link}: ${path} does not exist"
  else
    repo=$((repo + 1))
  fi
done <<<"${links}"

if [[ ${repo} -eq 0 && ${refused} -eq 0 ]]; then
  closed "${file} links to no repo path: nothing to check"
fi

echo "claude-md-check: CLAUDE.md ${size} bytes (limit ${LIMIT}), ${repo} repo link(s), ${external} http(s) link(s) not fetched, ${refused} refused"
[[ ${refused} -eq 0 ]]
