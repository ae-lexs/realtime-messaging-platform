#!/usr/bin/env bash
# Pin check (#113). Fails when a file in docker/ or .github/workflows/ installs
# a tool at @latest, reads stable.txt, or runs `go install` with a version that
# isn't a name from versions.env. Rules: scripts/pin_check.py; standard:
# CONTRIBUTING.md, Tool versions.
#
# Usage: scripts/pin-check.sh [ROOT]
#   ROOT defaults to the repo root; the test suite passes a fixture folder.
#   `make pin-check` runs it; so do ci-local, ci-fast and CI's claims-check job.
#
# The rules run in a pinned uv container (standard library only), as the
# claims check does. ROOT is mounted read-only; no temp path is made.
# Exit 0: pass. Exit 1: a line is refused. Exit 2: usage, a file that can't be
# read, or the container could not run.
set -euo pipefail

UV_IMAGE="ghcr.io/astral-sh/uv:0.9.5-python3.12-alpine"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

if [[ $# -gt 1 ]]; then
  echo "pin-check: usage: scripts/pin-check.sh [ROOT]" >&2
  exit 2
fi
target="${1:-${SCRIPT_DIR}/..}"
if [[ ! -d "${target}" ]]; then
  echo "pin-check: usage: scripts/pin-check.sh [ROOT] (got: ${target}, not a folder)" >&2
  exit 2
fi
root="$(cd "${target}" && pwd -P)" || { echo "pin-check: can't resolve ${target}" >&2; exit 2; }

rc=0
docker run --rm \
  -v "${root}:/repo:ro" -v "${SCRIPT_DIR}/pin_check.py:/check.py:ro" \
  -e UV_NO_CACHE=1 "${UV_IMAGE}" \
  uv run --quiet --script /check.py /repo || rc=$?
if [[ ${rc} -gt 2 ]]; then
  echo "pin-check: FAILED CLOSED, the container exited ${rc}" >&2
  exit 2
fi
exit "${rc}"
