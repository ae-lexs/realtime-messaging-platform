#!/usr/bin/env bash
# govulncheck check (#94). Fails when RMP code calls a known vulnerability from
# the Go vulnerability database, unless the finding has no tagged fix and is
# waived in scripts/govulncheck-waivers.json (#94 D2 (b)).
# Rules: scripts/govulncheck_check.py; standard: CONTRIBUTING.md, govulncheck.
#
# Usage: scripts/govulncheck.sh [SCAN_JSON]
#   No argument: scan this tree. `make govulncheck` runs it; CI runs it on every
#   PR, on every push to main and weekly (#94 D4). The pre-commit hook and the
#   factory's gate-check don't: a networked scan of a few minutes (Alexis,
#   2026-12-05, #94 D5).
#   SCAN_JSON: judge recorded `govulncheck -format json` output instead of
#   scanning (the fixture test, scripts/tests/govulncheck.test.sh).
#   GOVULNCHECK_WAIVERS selects the waiver file (default
#   scripts/govulncheck-waivers.json).
#
# The scan runs in a pinned image (#94 D1 (a)): Go 1.26 floating, like the
# images RMP ships, because source mode judges the standard library by the Go
# that runs it (govulncheck doc.go); govulncheck and the proto generators at
# the versions below. gen/ is not committed, so a copy of the tree, made
# inside the container, is generated first; the working tree is never
# written. The judging runs in a pinned uv container (standard library only),
# as the other checks do.
# Exit 0: pass. Exit 1: an unwaived called vulnerability or a bad waiver.
# Exit 2: usage, unreadable input, or a step that could not run.
set -euo pipefail

GO_IMAGE="golang:1.26-bookworm"
UV_IMAGE="ghcr.io/astral-sh/uv:0.9.5-python3.12-alpine"
GOVULNCHECK_VERSION="v1.10.0"
BUF_VERSION="v1.76.0"
PROTOC_GEN_GO_VERSION="v1.36.12"         # google.golang.org/protobuf in go.mod
PROTOC_GEN_GO_GRPC_VERSION="v1.6.2"
PROTOC_GEN_GRPC_GATEWAY_VERSION="v2.30.0" # grpc-gateway/v2 in go.mod
CACHE_VOLUME="rmp-govulncheck-go-cache"   # module and build cache, local runs only

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd -P)"
WAIVERS="${GOVULNCHECK_WAIVERS:-${SCRIPT_DIR}/govulncheck-waivers.json}"

if [[ $# -gt 1 || ( $# -eq 1 && ! -f "$1" ) ]]; then
  echo "govulncheck: usage: scripts/govulncheck.sh [SCAN_JSON] (got: $*; not a file)" >&2
  exit 2
fi
if [[ ! -f "${WAIVERS}" ]]; then
  echo "govulncheck: waiver file not found: ${WAIVERS} ([] for none)" >&2
  exit 2
fi

# One resolved directory, so Docker can mount it (macOS /var -> /private/var).
# Made on its own line, each step checked, and the trap set only after: a failed
# mktemp nested in cd's arguments makes bash 3.2 run cd "" (a no-op), and the
# trap would then remove the current folder (#94 review F2; factory#68).
work="$(mktemp -d)" || { echo "govulncheck: FAILED CLOSED, cannot create a temp folder" >&2; exit 2; }
[[ -n "${work}" && -d "${work}" ]] || { echo "govulncheck: FAILED CLOSED, cannot create a temp folder" >&2; exit 2; }
work="$(cd "${work}" && pwd -P)" || { echo "govulncheck: FAILED CLOSED, cannot resolve the temp folder" >&2; exit 2; }
trap 'rm -rf "${work}"' EXIT
cp "${WAIVERS}" "${work}/waivers.json" || { echo "govulncheck: cannot copy ${WAIVERS}" >&2; exit 2; }

if [[ $# -eq 1 ]]; then
  cp "$1" "${work}/scan.json" || { echo "govulncheck: cannot copy $1" >&2; exit 2; }
else
  echo "govulncheck: scanning with govulncheck ${GOVULNCHECK_VERSION} in ${GO_IMAGE} (a few minutes on a cold cache)" >&2
  # The tree is mounted read-only and copied inside the container, without
  # .git and gen/ (uncommitted changes included), so gen/ is generated there.
  # The container runs as root: it writes only /out/scan.json to the host, a
  # file in a directory this script owns, so the cleanup can remove it (#94:
  # gen/ written into a bind mount left root-owned directories on Linux).
  rc=0
  docker run --rm \
    -v "${ROOT}:/repo:ro" -v "${work}:/out" -v "${CACHE_VOLUME}:/root/go-cache" \
    -e GOMODCACHE=/root/go-cache/mod -e GOCACHE=/root/go-cache/build \
    "${GO_IMAGE}" bash -c '
      set -euo pipefail
      mkdir /src
      tar -C /repo --exclude=./.git --exclude=./gen -cf - . | tar -C /src -xf -
      go install "github.com/bufbuild/buf/cmd/buf@'"${BUF_VERSION}"'"
      go install "google.golang.org/protobuf/cmd/protoc-gen-go@'"${PROTOC_GEN_GO_VERSION}"'"
      go install "google.golang.org/grpc/cmd/protoc-gen-go-grpc@'"${PROTOC_GEN_GO_GRPC_VERSION}"'"
      go install "github.com/grpc-ecosystem/grpc-gateway/v2/protoc-gen-grpc-gateway@'"${PROTOC_GEN_GRPC_GATEWAY_VERSION}"'"
      go install "golang.org/x/vuln/cmd/govulncheck@'"${GOVULNCHECK_VERSION}"'"
      cd /src/proto && buf generate
      cd /src && govulncheck -format json ./... >/out/scan.json
    ' >&2 || rc=$?
  # With -format json govulncheck exits 0 on findings: any other exit is an error.
  if [[ ${rc} -ne 0 ]]; then
    echo "govulncheck: FAILED CLOSED, the scan exited ${rc} (copy, tool install, buf generate or govulncheck; see above)" >&2
    exit 2
  fi
fi

rc=0
docker run --rm \
  -v "${work}:/in:ro" -v "${SCRIPT_DIR}/govulncheck_check.py:/check.py:ro" \
  -e UV_NO_CACHE=1 "${UV_IMAGE}" \
  uv run --quiet --script /check.py /in/scan.json /in/waivers.json || rc=$?
if [[ ${rc} -gt 2 ]]; then
  echo "govulncheck: FAILED CLOSED, the container exited ${rc}" >&2
  exit 2
fi
exit "${rc}"
