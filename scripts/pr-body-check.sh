#!/usr/bin/env bash
# PR body check (#84). Fails when a PR body is missing a heading of
# .github/pull_request_template.md, has an empty section, or has a claim item
# (a list item under What, How Tested, Trade-offs or Rollout and verification) with no
# link. Prints how many "(no link: <reason>)" escapes the body uses.
# Rules: scripts/pr_body_check.py; standard: CONTRIBUTING.md, PR Description Template.
#
# Usage: scripts/pr-body-check.sh BODY_FILE
#   PR_TEMPLATE selects the template (default .github/pull_request_template.md).
#   `make pr-body-check BODY=<file>` or `PR=<number>` runs it locally; CI runs
#   it on every PR. The pre-commit hook and the factory's gate-check don't: a
#   PR body exists only on GitHub (Alexis, 2026-12-05, #84 D3).
#
# The rules run in a pinned uv container (standard library only), as the ADR
# amendment check does. Exit 0: pass. Exit 1: the body fails. Exit 2: usage, a
# missing file or template, or the container could not run.
set -euo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2

UV_IMAGE="ghcr.io/astral-sh/uv:0.9.5-python3.12-alpine"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd -P)"
TEMPLATE="${PR_TEMPLATE:-${ROOT}/.github/pull_request_template.md}"

if [[ $# -ne 1 || ! -f "$1" ]]; then
  echo "pr-body-check: usage: scripts/pr-body-check.sh BODY_FILE (got: ${1:-nothing}, not a file)" >&2
  exit 2
fi
if [[ ! -f "${TEMPLATE}" ]]; then
  echo "pr-body-check: template not found: ${TEMPLATE}" >&2
  exit 2
fi

# Copy both into one resolved directory, so Docker can mount it (macOS /var -> /private/var).
# Resolved by the helper (scripts/lib/tmp.sh), which fails closed.
tmp_dir work
trap 'rm -rf "${work}"' EXIT
cp "${TEMPLATE}" "${work}/template.md"
cp "$1" "${work}/body.md"

rc=0
docker run --rm \
  -v "${work}:/in:ro" -v "${SCRIPT_DIR}/pr_body_check.py:/check.py:ro" \
  -e UV_NO_CACHE=1 "${UV_IMAGE}" \
  uv run --quiet --script /check.py /in/template.md /in/body.md || rc=$?
if [[ ${rc} -gt 2 ]]; then
  echo "pr-body-check: FAILED CLOSED, the container exited ${rc}" >&2
  exit 2
fi
exit "${rc}"
