#!/usr/bin/env bash
# shared-from: ae-lexs/ai-software-factory@b93c3dffa5aaddaa6d94daec88c6dec17e59dd4b scripts/shared-drift-check.sh
# Shared scripts have one source, ae-lexs/ai-software-factory. A repo that uses
# one keeps a copy with a header line naming the source commit and path:
#   # shared-from: ae-lexs/ai-software-factory@<40-hex commit> <path>
# on line 2 after a shebang, otherwise on line 1. This check fails when a copy,
# with that header line removed, differs from the source at the pinned commit
# (factory#19). Standard: the "Shared scripts" section of
# https://github.com/ae-lexs/ai-software-factory/blob/main/standards/hooks-and-checks.md
#
# Usage: scripts/shared-drift-check.sh [FILE...]
#   With no FILE, checks every tracked file in the repo (from its top level)
#   whose line 1 or 2 is a header; a header quoted further down is not a copy.
# Source: https://raw.githubusercontent.com/<repo>/<commit>/<path>. Test seam:
# SHARED_SOURCE_REPO=<local git clone> reads `git cat-file blob <commit>:<path>`.
#
# Exit 0: every copy matches its source. Exit 1: a copy differs (each is named,
# with a diff). Exit 2: usage; a header that is malformed, misplaced, names a
# repo other than the source, pins less than a full commit, or has a path with
# '.', '..' or '%' (it must stay inside the source repo); a source that
# can't be fetched; or no file to check at all: an empty run is not a pass.
set -euo pipefail
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2

SOURCE_REPO="ae-lexs/ai-software-factory"
hdr_re='^# shared-from: ([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)@([^ ]+) ([^ ]+)$'
die() { echo "shared-drift-check: FAILED CLOSED. $*" >&2; exit 2; }
tmp=""
tmp_dir tmp
trap 'rm -rf "${tmp}"' EXIT

files=()
if [[ $# -gt 0 ]]; then
  files=("$@")
else
  # From the top level, so a run in a subdirectory still checks the whole repo
  # (review F6). Only a header on line 1 or 2 marks a copy.
  top="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not in a git repo; name the files to check"
  # -z: git quotes non-ASCII paths otherwise, and a quoted path can't be read
  # (review R2-2). A discovered file that can't be read fails closed.
  while IFS= read -r -d '' f; do
    [[ -f "${top}/${f}" && -r "${top}/${f}" ]] || die "${f} is tracked with a header but can't be read"
    if sed -n '1,2p' "${top}/${f}" | grep -q '^# shared-from: '; then files+=("${top}/${f}"); fi
  done < <(git -C "${top}" grep -z -l -E '^# shared-from: ' 2>/dev/null || true)
fi
[[ ${#files[@]} -gt 0 ]] || die "no file carries a '# shared-from:' header, so nothing was checked"

src="${tmp}/source"
drift=0
for f in "${files[@]}"; do
  name="${f#"${top:-}/"}"
  [[ -f "${f}" && -r "${f}" ]] || die "${name} is not a readable file"
  l1="$(sed -n 1p "${f}")"; l2="$(sed -n 2p "${f}")"
  # Placement (review F2): line 2 only after a shebang; line 1 never above one.
  if [[ "${l1}" == '# shared-from: '* ]]; then
    n=1; line="${l1}"
    [[ "${l2}" != '#!'* ]] || die "${name}: the header is above the shebang; put it on line 2"
  elif [[ "${l2}" == '# shared-from: '* ]]; then
    n=2; line="${l2}"
    [[ "${l1}" == '#!'* ]] || die "${name}: a header on line 2 must follow a shebang on line 1"
  else
    die "${name} has no '# shared-from:' header on line 1 or 2"
  fi
  [[ "${line}" =~ ${hdr_re} ]] || die "${name}: malformed header: ${line}"
  repo="${BASH_REMATCH[1]}"; commit="${BASH_REMATCH[2]}"; path="${BASH_REMATCH[3]}"
  # One source (review F1): a header naming another repo could pin an edited copy.
  [[ "${repo}" == "${SOURCE_REPO}" ]] || die "${name}: the header names ${repo}; the only source is ${SOURCE_REPO}"
  [[ "${commit}" =~ ^[0-9a-f]{40}$ ]] || die "${name}: the header must pin a full 40-hex commit, got '${commit}'"
  # The path stays inside the source repo (review R2-1): plain segments only, no
  # '.' or '..' (curl would resolve them out of the repo) and no '%' escapes.
  # A segment may start with a dot (.githooks/); a leading '/' is refused.
  [[ "${path}" =~ ^[A-Za-z0-9_.][A-Za-z0-9_./-]*$ && "/${path}/" != *"/./"* && "/${path}/" != *"/../"* ]] \
    || die "${name}: the header path '${path}' must be a plain repo-relative path (no '.', '..' or '%')"

  rm -f "${src}"  # never compare against the previous file's source (review F5)
  if [[ -n "${SHARED_SOURCE_REPO:-}" ]]; then
    # cat-file blob refuses a tree, as the raw URL would (review F4).
    git -C "${SHARED_SOURCE_REPO}" cat-file blob "${commit}:${path}" >"${src}" 2>/dev/null \
      || die "${name}: ${commit}:${path} is not a file in ${SHARED_SOURCE_REPO}"
  else
    curl -fsSL --path-as-is --max-time 30 --retry 2 "https://raw.githubusercontent.com/${repo}/${commit}/${path}" -o "${src}" \
      || die "${name}: cannot fetch ${repo}@${commit} ${path}"
  fi
  [[ -f "${src}" ]] || die "${name}: the fetch of ${repo}@${commit} ${path} wrote nothing"

  sed "${n}d" "${f}" >"${tmp}/copy"
  if cmp -s "${tmp}/copy" "${src}"; then
    echo "same     ${name}  (${repo}@${commit:0:7} ${path})"
  else
    echo "DIFFERS  ${name}  (${repo}@${commit:0:7} ${path})" >&2
    diff -u --label "source ${path}@${commit:0:7}" --label "copy ${name} (header removed)" "${src}" "${tmp}/copy" >&2 || true
    drift=1
  fi
done

if [[ ${drift} -ne 0 ]]; then
  echo "shared-drift-check: FAILED. A copy differs from its source. Change the source in the factory, then copy it with a new header; never edit the copy." >&2
  exit 1
fi
echo "shared-drift-check: ok (${#files[@]} file(s))"
