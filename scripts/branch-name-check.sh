#!/usr/bin/env bash
# Branch-name check (#83). Fails when a branch is not <type>/<issue>-<slug>,
# with a type from the Types table in CONTRIBUTING.md. Prints the allowed types
# and how to render a correct name.
# Rules: scripts/branch_name_check.py; standard: CONTRIBUTING.md, Branch Names.
#
# Usage: scripts/branch-name-check.sh BRANCH
#   BRANCH_NAME_RULES selects the rules file (default CONTRIBUTING.md).
#   `make branch-name-check` checks the current branch, `BRANCH=<name>` another;
#   CI runs it on every PR's head ref. The pre-commit hook and the factory's
#   gate-check don't (Alexis, 2026-12-05, #83 D2).
#
# The rules run in a pinned uv container (standard library only), as the other
# checks do. Exit 0: pass. Exit 1: the name fails. Exit 2: usage, rules without
# the table, or the container could not run.
set -euo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2

UV_IMAGE="ghcr.io/astral-sh/uv:0.9.5-python3.12-alpine"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd -P)"
RULES="${BRANCH_NAME_RULES:-${ROOT}/CONTRIBUTING.md}"

if [[ $# -ne 1 || -z "$1" ]]; then
  echo "branch-name-check: usage: scripts/branch-name-check.sh BRANCH (got: ${1:-nothing})" >&2
  exit 2
fi
if [[ ! -f "${RULES}" ]]; then
  echo "branch-name-check: rules not found: ${RULES}" >&2
  exit 2
fi

# Copy the rules into one resolved directory, so Docker can mount it (macOS /var -> /private/var).
# Resolved by the helper (scripts/lib/tmp.sh), which fails closed.
tmp_dir work
trap 'rm -rf "${work}"' EXIT
cp "${RULES}" "${work}/rules.md"

rc=0
docker run --rm \
  -v "${work}:/in:ro" -v "${SCRIPT_DIR}/branch_name_check.py:/check.py:ro" \
  -e UV_NO_CACHE=1 "${UV_IMAGE}" \
  uv run --quiet --script /check.py /in/rules.md "$1" || rc=$?
if [[ ${rc} -gt 2 ]]; then
  echo "branch-name-check: FAILED CLOSED, the container exited ${rc}" >&2
  exit 2
fi
exit "${rc}"
