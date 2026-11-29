#!/usr/bin/env bash
# shared-from: ae-lexs/ai-software-factory@bffe20089a14367f18a4d9487ae0ab5f84c00045 scripts/shared-drift-check.sh
# Shared scripts have one source, ae-lexs/ai-software-factory. A repo that uses
# one keeps a copy with a header line naming the source commit and path:
#   # shared-from: ae-lexs/ai-software-factory@<40-hex commit> <path>
# on line 2 after a shebang, otherwise on line 1. This check fails when a copy,
# with that header line removed, differs from the source at the pinned commit
# (factory#19). Standard: the "Shared scripts" section of
# https://github.com/ae-lexs/ai-software-factory/blob/main/standards/hooks-and-checks.md
#
# Usage: scripts/shared-drift-check.sh [FILE...]
#   With no FILE, checks every tracked file that carries a header (git grep).
# Source: https://raw.githubusercontent.com/<repo>/<commit>/<path>. Test seam:
# SHARED_SOURCE_REPO=<local git clone> reads `git show <commit>:<path>` instead.
#
# Exit 0: every copy matches its source. Exit 1: a copy differs (each is named,
# with a diff). Exit 2: usage, a file without a valid header (a full commit is
# required), a source that can't be fetched, or no file to check at all: an
# empty run is not a pass.
set -euo pipefail

hdr_re='^# shared-from: ([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)@([^ ]+) ([^ ]+)$'
tmp="$(mktemp -d)" || { echo "shared-drift-check: FAILED CLOSED. cannot create a temporary directory" >&2; exit 2; }
trap 'rm -rf "${tmp}"' EXIT

if [[ $# -gt 0 ]]; then
  files=("$@")
else
  files=()
  while IFS= read -r f; do files+=("${f}"); done < <(git grep -l -E '^# shared-from: ' -- . 2>/dev/null || true)
fi
[[ ${#files[@]} -gt 0 ]] || { echo "shared-drift-check: FAILED CLOSED. no file carries a '# shared-from:' header, so nothing was checked" >&2; exit 2; }

drift=0
for f in "${files[@]}"; do
  [[ -f "${f}" && -r "${f}" ]] || { echo "shared-drift-check: FAILED CLOSED. ${f} is not a readable file" >&2; exit 2; }
  n=0; line=""
  for i in 1 2; do
    l="$(sed -n "${i}p" "${f}")"
    if [[ "${l}" == '# shared-from: '* ]]; then n=${i}; line="${l}"; break; fi
  done
  [[ ${n} -gt 0 ]] || { echo "shared-drift-check: FAILED CLOSED. ${f} has no '# shared-from:' header on line 1 or 2" >&2; exit 2; }
  [[ "${line}" =~ ${hdr_re} ]] || { echo "shared-drift-check: FAILED CLOSED. ${f}: malformed header: ${line}" >&2; exit 2; }
  repo="${BASH_REMATCH[1]}"; commit="${BASH_REMATCH[2]}"; path="${BASH_REMATCH[3]}"
  [[ "${commit}" =~ ^[0-9a-f]{40}$ ]] || { echo "shared-drift-check: FAILED CLOSED. ${f}: the header must pin a full 40-hex commit, got '${commit}'" >&2; exit 2; }

  src="${tmp}/source"
  if [[ -n "${SHARED_SOURCE_REPO:-}" ]]; then
    git -C "${SHARED_SOURCE_REPO}" show "${commit}:${path}" >"${src}" 2>/dev/null \
      || { echo "shared-drift-check: FAILED CLOSED. ${f}: ${commit}:${path} not found in ${SHARED_SOURCE_REPO}" >&2; exit 2; }
  else
    curl -fsSL --retry 2 "https://raw.githubusercontent.com/${repo}/${commit}/${path}" -o "${src}" \
      || { echo "shared-drift-check: FAILED CLOSED. ${f}: cannot fetch ${repo}@${commit} ${path}" >&2; exit 2; }
  fi

  sed "${n}d" "${f}" >"${tmp}/copy"
  if cmp -s "${tmp}/copy" "${src}"; then
    echo "same     ${f}  (${repo}@${commit:0:7} ${path})"
  else
    echo "DIFFERS  ${f}  (${repo}@${commit:0:7} ${path})" >&2
    diff -u --label "source ${path}@${commit:0:7}" --label "copy ${f} (header removed)" "${src}" "${tmp}/copy" >&2 || true
    drift=1
  fi
done

if [[ ${drift} -ne 0 ]]; then
  echo "shared-drift-check: FAILED. A copy differs from its source. Change the source in the factory, then copy it with a new header; never edit the copy." >&2
  exit 1
fi
echo "shared-drift-check: ok (${#files[@]} file(s))"
