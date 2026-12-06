#!/usr/bin/env bash
# PR title check (#82). Fails when a PR title, the squash commit's subject on
# main, is not <type>[(<scope>)][!]: <description> with a type and scope from
# the Types and Scopes tables in CONTRIBUTING.md. Prints the allowed ones.
# Rules: scripts/pr_title_check.py; standard: CONTRIBUTING.md, Commit Conventions.
#
# Usage: scripts/pr-title-check.sh TITLE_FILE
#   PR_TITLE_RULES selects the rules file (default CONTRIBUTING.md).
#   `make pr-title-check TITLE='...'`, `TITLE_FILE=<file>` or `PR=<number>` runs
#   it locally; CI runs it on every PR. The pre-commit hook and the factory's
#   gate-check don't: a PR title exists only on GitHub (Alexis, 2026-12-05, #82 D2).
#
# The rules run in a pinned uv container (standard library only), as the other
# checks do. Exit 0: pass. Exit 1: the title fails. Exit 2: usage, a missing
# file, rules without the tables, or the container could not run.
set -euo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2

UV_IMAGE="ghcr.io/astral-sh/uv:0.9.5-python3.12-alpine"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd -P)"
RULES="${PR_TITLE_RULES:-${ROOT}/CONTRIBUTING.md}"

if [[ $# -ne 1 || ! -f "$1" ]]; then
  echo "pr-title-check: usage: scripts/pr-title-check.sh TITLE_FILE (got: ${1:-nothing}, not a file)" >&2
  exit 2
fi
if [[ ! -f "${RULES}" ]]; then
  echo "pr-title-check: rules not found: ${RULES}" >&2
  exit 2
fi

# Copy both into one resolved directory, so Docker can mount it (macOS /var -> /private/var).
# Resolved by the helper (scripts/lib/tmp.sh), which fails closed.
tmp_dir work
trap 'rm -rf "${work}"' EXIT
cp "${RULES}" "${work}/rules.md"
cp "$1" "${work}/title.txt"

rc=0
docker run --rm \
  -v "${work}:/in:ro" -v "${SCRIPT_DIR}/pr_title_check.py:/check.py:ro" \
  -e UV_NO_CACHE=1 "${UV_IMAGE}" \
  uv run --quiet --script /check.py /in/rules.md /in/title.txt || rc=$?
if [[ ${rc} -gt 2 ]]; then
  echo "pr-title-check: FAILED CLOSED, the container exited ${rc}" >&2
  exit 2
fi
exit "${rc}"
