#!/usr/bin/env bash
# Layer check (#87). Fails when a package imports across the layer rules in
# arch-go.yml: domain must not import app, port or adapter; app must not import
# port or adapter; port must not import adapter; no service imports another
# service's packages; internal/events imports nothing internal (#87 D2 (b)).
# Standard: CONTRIBUTING.md §Dependency Rule.
#
# Usage: scripts/arch-check.sh
#   `make lint-arch` runs it; so do `make ci-local`, `make ci-fast` and CI's
#   Architecture job (#87 D3).
#
# arch-go runs at the version below in a pinned Go image (#87 D4), not the
# toolbox's floating install. The tree is mounted read-only and copied inside
# the container without .git and gen/, so the working tree is never written.
# arch-go reads imports from the source, so gen/ (not committed) isn't needed.
#
# Exit 0: every rule passes. Exit 1: a rule fails (arch-go names the rule and
# the package). Exit 2: the check could not run, or ran no rule: a config arch-go
# can't read gives "Total Rules: 0", which is a refusal, not a pass (#87 E1).
set -euo pipefail

GO_IMAGE="golang:1.26-bookworm"
ARCH_GO_VERSION="v1.7.0"
CACHE_VOLUME="rmp-arch-check-go-cache"   # module and build cache, local runs only

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd -P)"

if [[ $# -ne 0 ]]; then
  echo "arch-check: usage: scripts/arch-check.sh (got: $*)" >&2
  exit 2
fi
if [[ ! -f "${ROOT}/arch-go.yml" ]]; then
  echo "arch-check: FAILED CLOSED, ${ROOT}/arch-go.yml not found" >&2
  exit 2
fi

# One resolved directory, so Docker can mount it (macOS /var -> /private/var).
# Made on its own line, each step checked, the trap set only after (factory#68).
work="$(mktemp -d)" || { echo "arch-check: FAILED CLOSED, cannot create a temp folder" >&2; exit 2; }
[[ -n "${work}" && -d "${work}" ]] || { echo "arch-check: FAILED CLOSED, cannot create a temp folder" >&2; exit 2; }
work="$(cd "${work}" && pwd -P)" || { echo "arch-check: FAILED CLOSED, cannot resolve the temp folder" >&2; exit 2; }
trap 'rm -rf "${work}"' EXIT

echo "arch-check: arch-go ${ARCH_GO_VERSION} in ${GO_IMAGE}" >&2
# The container writes /out/arch-go.log and /out/rc. Exit 3 from the container
# means the copy or the install failed, before arch-go ran.
rc=0
docker run --rm \
  -v "${ROOT}:/repo:ro" -v "${work}:/out" -v "${CACHE_VOLUME}:/root/go-cache" \
  -e GOMODCACHE=/root/go-cache/mod -e GOCACHE=/root/go-cache/build \
  "${GO_IMAGE}" bash -c '
    set -uo pipefail
    mkdir /src || exit 3
    tar -C /repo --exclude=./.git --exclude=./gen -cf - . | tar -C /src -xf - || exit 3
    go install "github.com/arch-go/arch-go@'"${ARCH_GO_VERSION}"'" || exit 3
    cd /src || exit 3
    arch-go >/out/arch-go.log 2>&1
    echo "$?" >/out/rc
  ' >&2 || rc=$?
if [[ ${rc} -ne 0 ]]; then
  echo "arch-check: FAILED CLOSED, the container exited ${rc} (copy or arch-go install; see above)" >&2
  exit 2
fi
if [[ ! -f "${work}/arch-go.log" || ! -f "${work}/rc" ]]; then
  echo "arch-check: FAILED CLOSED, arch-go left no output" >&2
  exit 2
fi
cat "${work}/arch-go.log"

arch_rc="$(cat "${work}/rc")"
rules="$(sed -n 's/^Total Rules:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "${work}/arch-go.log" | head -n 1)"
if [[ -z "${rules}" ]]; then
  echo "arch-check: FAILED CLOSED, no 'Total Rules' line in arch-go's output" >&2
  exit 2
fi
if [[ "${rules}" -eq 0 ]]; then
  echo "arch-check: FAILED CLOSED, arch-go ran 0 rules (is arch-go.yml in arch-go's schema?)" >&2
  exit 2
fi
case "${arch_rc}" in
  0) echo "arch-check: PASS (${rules} rules)" >&2; exit 0 ;;
  1) echo "arch-check: FAILED, a layer rule is broken (see above)" >&2; exit 1 ;;
  *) echo "arch-check: FAILED CLOSED, arch-go exited ${arch_rc}" >&2; exit 2 ;;
esac
