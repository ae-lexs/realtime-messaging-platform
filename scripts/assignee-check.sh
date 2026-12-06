#!/usr/bin/env bash
# Assignee check (#92). Fails when a PR has no assignee: every PR is assigned
# (ae-lexs/ai-software-factory#39). Any assignee passes (#92 D2).
# Rules: scripts/assignee_check.py; standard: CONTRIBUTING.md, Assignees.
#
# Usage: scripts/assignee-check.sh ASSIGNEES_FILE
#   ASSIGNEES_FILE is a JSON list of user objects (the pull_request event's
#   `assignees`). `make assignee-check ASSIGNEES_FILE=<file>` or `PR=<number>`
#   runs it locally; CI runs it on every PR and when the PR is assigned or
#   unassigned. The pre-commit hook and the factory's gate-check don't: an
#   assignee exists only on GitHub (Alexis, 2026-12-05, #92 D4).
#
# The rules run in a pinned uv container (standard library only), as the other
# checks do. Exit 0: pass. Exit 1: no assignee. Exit 2: usage, a missing or
# malformed file, or the container could not run.
set -euo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2

UV_IMAGE="ghcr.io/astral-sh/uv:0.9.5-python3.12-alpine"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

if [[ $# -ne 1 || ! -f "$1" ]]; then
  echo "assignee-check: usage: scripts/assignee-check.sh ASSIGNEES_FILE (got: ${1:-nothing}, not a file)" >&2
  exit 2
fi

# Copy into one resolved directory, so Docker can mount it (macOS /var -> /private/var).
# Resolved by the helper (scripts/lib/tmp.sh), which fails closed.
tmp_dir work
trap 'rm -rf "${work}"' EXIT
cp "$1" "${work}/assignees.json"

rc=0
docker run --rm \
  -v "${work}:/in:ro" -v "${SCRIPT_DIR}/assignee_check.py:/check.py:ro" \
  -e UV_NO_CACHE=1 "${UV_IMAGE}" \
  uv run --quiet --script /check.py /in/assignees.json || rc=$?
if [[ ${rc} -gt 2 ]]; then
  echo "assignee-check: FAILED CLOSED, the container exited ${rc}" >&2
  exit 2
fi
exit "${rc}"
