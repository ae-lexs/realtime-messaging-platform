#!/usr/bin/env bash
# shared-from: ae-lexs/ai-software-factory@668d37f2ded8c37d7f787db0271e00ab83fd72f3 scripts/gitleaks-scan.sh
# Scan for secrets with gitleaks in Docker. Nothing is installed on the host.
#
# Usage: scripts/gitleaks-scan.sh staged    (the pre-commit hook)
#        scripts/gitleaks-scan.sh history   (make scan: every commit, as CI does)
#
# Works from a git worktree. A worktree's .git is a file that points into the
# main clone's git directory, outside the working folder, so mounting only the
# working folder leaves gitleaks with no repository: it logs "not a git
# repository", scans 0 bytes and exits 0. Both folders are mounted here, at
# their host paths, so the pointer resolves inside the container.
#
# Fails closed. Any gitleaks error line fails the scan, and so does a scan that
# read nothing while there was something to read: staged added lines but 0
# bytes scanned, or fewer commits scanned than history holds (merges included).
# A history scan of a shallow clone fails too: there, git and gitleaks agree on
# a truncated history, so the count guard alone can't see what is missing.
#
# CI runs this script (`history`), so the server-side backstop has the same
# guards as `make scan`. Tests: scripts/tests/gitleaks-scan.test.sh.
set -euo pipefail
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2

GITLEAKS_IMAGE="ghcr.io/gitleaks/gitleaks:v8.28.0"
MODE="${1:?usage: gitleaks-scan.sh staged|history}"

ROOT="$(cd "$(git rev-parse --show-toplevel)" && pwd -P)"
COMMON="$(cd "$(git rev-parse --git-common-dir)" && pwd -P)"

mounts=(-v "${ROOT}:${ROOT}")
case "${COMMON}/" in
  "${ROOT}/"*) ;;                          # a normal clone: .git is inside ROOT
  *) mounts+=(-v "${COMMON}:${COMMON}") ;; # a worktree: mount the common git dir too
esac

# `git commit -a` (and `git commit <path>`) runs the hook against a temporary
# index named in GIT_INDEX_FILE. Without it the container reads the real index,
# which holds none of those changes, and scans 0 bytes. Pass it through, as an
# absolute path; it lives inside the git directory, which is mounted above.
envs=()
if [[ -n "${GIT_INDEX_FILE:-}" ]]; then
  idx="${GIT_INDEX_FILE}"
  [[ "${idx}" = /* ]] || idx="${PWD}/${idx}"
  envs+=(-e "GIT_INDEX_FILE=${idx}")
fi

case "${MODE}" in
  staged)  args=(--staged) ;;
  # -m: give merge commits a patch against each parent. Without it `git log -p`
  # shows no diff for a merge, so lines that only a merge introduced (an "evil
  # merge") are never scanned: a fake token added that way passed.
  history) args=(--verbose "--log-opts=--all --full-history -m") ;;
  *) echo "gitleaks-scan: unknown mode '${MODE}' (staged|history)" >&2; exit 2 ;;
esac

if [[ "${MODE}" == history && "$(git rev-parse --is-shallow-repository)" == true ]]; then
  echo "gitleaks-scan: FAILED (shallow clone: history is incomplete; CI needs checkout fetch-depth: 0)" >&2
  exit 1
fi

log=""
tmp_file log
trap 'rm -f "${log}"' EXIT

set +e
docker run --rm "${mounts[@]}" "${envs[@]+"${envs[@]}"}" -w "${ROOT}" "${GITLEAKS_IMAGE}" \
  git "${ROOT}" "${args[@]}" --redact --no-banner --exit-code 1 2>&1 | tee "${log}"
status="${PIPESTATUS[0]}"
set -e

if [[ "${status}" -ne 0 ]]; then
  echo "gitleaks-scan: FAILED (gitleaks exit ${status}: a leak was found or the scan errored)" >&2
  exit "${status}"
fi

plain="$(sed 's/\x1b\[[0-9;]*m//g' "${log}")"

if grep -q ' ERR ' <<<"${plain}"; then
  echo "gitleaks-scan: FAILED (gitleaks logged an error; the scan is not trustworthy)" >&2
  exit 1
fi

case "${MODE}" in
  staged)
    added="$(git diff --cached --numstat | awk '{ a += ($1 == "-" ? 0 : $1) } END { print a + 0 }')"
    if [[ "${added}" -gt 0 ]] && grep -q 'scanned ~0 bytes' <<<"${plain}"; then
      echo "gitleaks-scan: FAILED (${added} staged lines added, but gitleaks scanned 0 bytes)" >&2
      exit 1
    fi
    ;;
  history)
    expected="$(git rev-list --count --all)"
    scanned="$(sed -n 's/.*INF \([0-9][0-9]*\) commits scanned.*/\1/p' <<<"${plain}" | tail -1)"
    if [[ "${expected}" -gt 0 ]] && [[ "${scanned:-0}" -lt "${expected}" ]]; then
      echo "gitleaks-scan: FAILED (${expected} commits in history, but gitleaks scanned ${scanned:-0})" >&2
      exit 1
    fi
    ;;
esac
