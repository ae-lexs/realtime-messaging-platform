#!/usr/bin/env bash
# shared-from: ae-lexs/ai-software-factory@668d37f2ded8c37d7f787db0271e00ab83fd72f3 scripts/adr-amendment-check.sh
# ADR amendment check (standards/adr-amendments.md). Fails when a change edits
# an ADR's decision text without a dated, versioned amendment entry that states
# its reason, evidence and security flag, and keeps the original text visible.
#
# Usage: scripts/adr-amendment-check.sh [BASE] [HEAD]
#   BASE defaults to origin/main, HEAD to HEAD. The diff is BASE...HEAD (from
#   the merge base), as a pull request sees it.
#   ADR_DIR selects the ADR folder (default docs/adr).
#
# git runs on the host; the rules run in a pinned uv container
# (scripts/adr_amendment_check.py, standard library only).
set -euo pipefail
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2

UV_IMAGE="ghcr.io/astral-sh/uv:0.9.5-python3.12-alpine"
BASE="${1:-origin/main}"
HEAD="${2:-HEAD}"
ADR_DIR="${ADR_DIR:-docs/adr}"

ROOT="$(cd "$(git rev-parse --show-toplevel)" && pwd -P)"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
cd "${ROOT}"

MB="$(git merge-base "${BASE}" "${HEAD}")"
files=()
while IFS= read -r f; do files+=("$f"); done < <(git diff --name-only --no-renames "${MB}" "${HEAD}" -- "${ADR_DIR}" | grep -E '\.md$' || true)
if [[ ${#files[@]} -eq 0 ]]; then
  echo "adr-amendment-check: no ADR changed between ${BASE} and ${HEAD}"
  exit 0
fi

work=""
tmp_dir work   # resolved, so Docker can mount it (macOS /var -> /private/var)
trap 'rm -rf "${work}"' EXIT
for f in "${files[@]}"; do
  mkdir -p "${work}/base/$(dirname "$f")" "${work}/head/$(dirname "$f")"
  if git cat-file -e "${MB}:${f}" 2>/dev/null; then git show "${MB}:${f}" >"${work}/base/${f}"; fi
  if git cat-file -e "${HEAD}:${f}" 2>/dev/null; then git show "${HEAD}:${f}" >"${work}/head/${f}"; fi
done

docker run --rm \
  -v "${work}:/snap:ro" -v "${SCRIPT_DIR}/adr_amendment_check.py:/check.py:ro" \
  -e UV_NO_CACHE=1 "${UV_IMAGE}" \
  uv run --quiet --script /check.py /snap/base /snap/head "${files[@]}"
