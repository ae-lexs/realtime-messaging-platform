#!/usr/bin/env bash
# Claims check (#89). Fails when a line of CONTRIBUTING.md or
# docs/standards/*.md says a rule is "enforced", "CI-enforced", "checked" or
# "blocking" but names no CI job, and no make target a CI job runs, in
# backticks, or names a tool that doesn't run. A bare tool or command never
# counts. Jobs and make calls are read from the workflows, targets from the
# Makefile. Rules and exemptions: scripts/claims_check.py;
# standard: CONTRIBUTING.md, Enforcement claims.
#
# Usage: scripts/claims-check.sh [ROOT]
#   ROOT defaults to the repo root; the test suite passes a fixture folder.
#   `make claims-check` runs it; so do ci-local, ci-fast and CI's claims-check job.
#
# The rules run in a pinned uv container (standard library only), as the PR
# body check does. ROOT is mounted read-only; no temp path is made.
# Exit 0: pass. Exit 1: a claim fails. Exit 2: usage, a config or doc that
# can't be read, or the container could not run.
set -euo pipefail

UV_IMAGE="ghcr.io/astral-sh/uv:0.9.5-python3.12-alpine"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

if [[ $# -gt 1 ]]; then
  echo "claims-check: usage: scripts/claims-check.sh [ROOT]" >&2
  exit 2
fi
target="${1:-${SCRIPT_DIR}/..}"
if [[ ! -d "${target}" ]]; then
  echo "claims-check: usage: scripts/claims-check.sh [ROOT] (got: ${target}, not a folder)" >&2
  exit 2
fi
root="$(cd "${target}" && pwd -P)" || { echo "claims-check: can't resolve ${target}" >&2; exit 2; }

rc=0
docker run --rm \
  -v "${root}:/repo:ro" -v "${SCRIPT_DIR}/claims_check.py:/check.py:ro" \
  -e UV_NO_CACHE=1 "${UV_IMAGE}" \
  uv run --quiet --script /check.py /repo || rc=$?
if [[ ${rc} -gt 2 ]]; then
  echo "claims-check: FAILED CLOSED, the container exited ${rc}" >&2
  exit 2
fi
exit "${rc}"
