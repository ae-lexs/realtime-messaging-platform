#!/usr/bin/env bash
# Generated-spec check (#140). Fails when the committed OpenAPI spec,
# api/v1/openapi.swagger.json, is not what proto/ generates at the pinned
# toolchain: a proto comment, a proto or a generator pin changed and nobody
# regenerated the spec. Nothing else noticed before: CI generated only the Go
# stubs (gen/, not committed).
#
# Usage: scripts/openapi-check.sh [--write]
#   `make openapi-check` runs it; so does CI's proto job.
#   `make openapi` runs it with --write: the generated spec replaces the
#   committed one. That is the way to regenerate the spec; `make proto` also
#   runs `buf dep update`, which rewrites proto/buf.lock (CONTRIBUTING.md).
#
# buf and protoc-gen-openapiv2 are installed on every run at BUF_VERSION and
# PROTOC_GEN_OPENAPIV2_VERSION from versions.env, in the golang:1.26-bookworm
# image, not taken from the toolbox: a toolbox image built from an older
# versions.env generates a different spec (#140 context E3). The tree is
# mounted read-only and proto/ is copied inside the container, so the working
# tree is written only by --write, and only on the host. No `buf dep update`:
# generation uses the committed proto/buf.lock.
#
# Exit 0: the specs match (or --write wrote the generated one). Exit 1: they
# differ; the diff is printed. Exit 2: the check could not run (a missing pin,
# template or committed spec, a failed container, no or an empty generated
# spec, a failed write): a refusal, never a pass.
set -euo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2

GO_IMAGE="golang:1.26-bookworm"
CACHE_VOLUME="rmp-openapi-check-cache"   # Go module, build and buf caches; a named volume, fresh on each CI runner
SPEC="api/v1/openapi.swagger.json"
TEMPLATE="proto/buf.gen.openapi.yaml"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd -P)"
# shellcheck source=scripts/lib/versions.sh
. "${SCRIPT_DIR}/lib/versions.sh" || exit 2

usage() {
  echo "openapi-check: usage: scripts/openapi-check.sh [--write] (got: $*)" >&2
  exit 2
}
write=0
case $# in
  0) ;;
  1) [[ "$1" == "--write" ]] || usage "$@"; write=1 ;;
  *) usage "$@" ;;
esac

BUF_VERSION="$(version "${ROOT}/versions.env" BUF_VERSION)" || exit 2
OPENAPIV2_VERSION="$(version "${ROOT}/versions.env" PROTOC_GEN_OPENAPIV2_VERSION)" || exit 2
if [[ ! -f "${ROOT}/${TEMPLATE}" ]]; then
  echo "openapi-check: FAILED CLOSED, ${TEMPLATE} not found" >&2
  exit 2
fi
if [[ ! -f "${ROOT}/${SPEC}" ]]; then
  echo "openapi-check: FAILED CLOSED, ${SPEC} not found (the spec is committed; restore it, then run make openapi)" >&2
  exit 2
fi

# One resolved directory, so Docker can mount it (macOS /var -> /private/var).
# tmp_dir sets it (printf -v); declared first so shellcheck sees the name.
work=""
tmp_dir work
trap 'rm -rf "${work}"' EXIT

echo "openapi-check: buf ${BUF_VERSION}, protoc-gen-openapiv2 ${OPENAPIV2_VERSION} in ${GO_IMAGE}" >&2
# The container writes /out/openapi.swagger.json. Exit 3: the copy or an
# install failed; exit 4: buf generate failed.
rc=0
docker run --rm \
  -v "${ROOT}:/repo:ro" -v "${work}:/out" -v "${CACHE_VOLUME}:/root/cache" \
  -e GOMODCACHE=/root/cache/mod -e GOCACHE=/root/cache/build -e BUF_CACHE_DIR=/root/cache/buf \
  "${GO_IMAGE}" bash -c '
    set -uo pipefail
    mkdir -p /src || exit 3
    cp -R /repo/proto /src/proto || exit 3
    go install "github.com/bufbuild/buf/cmd/buf@'"${BUF_VERSION}"'" || exit 3
    go install "github.com/grpc-ecosystem/grpc-gateway/v2/protoc-gen-openapiv2@'"${OPENAPIV2_VERSION}"'" || exit 3
    cd /src/proto || exit 3
    buf generate --template buf.gen.openapi.yaml --path messaging/v1/chatmgmt.proto || exit 4
    cp /src/api/v1/openapi.swagger.json /out/openapi.swagger.json || exit 3
  ' >&2 || rc=$?
if [[ ${rc} -ne 0 ]]; then
  echo "openapi-check: FAILED CLOSED, the container exited ${rc} (3: copy or install, 4: buf generate; see above)" >&2
  exit 2
fi
generated="${work}/openapi.swagger.json"
if [[ ! -s "${generated}" ]]; then
  echo "openapi-check: FAILED CLOSED, the generator left no spec, or an empty one" >&2
  exit 2
fi

# cmp: 0 same, 1 different, anything else could not compare (a refusal).
same=0
cmp -s "${ROOT}/${SPEC}" "${generated}" || same=$?
case "${same}" in
  0) echo "openapi-check: PASS (${SPEC} matches proto/)" >&2; exit 0 ;;
  1) ;;
  *) echo "openapi-check: FAILED CLOSED, could not compare ${SPEC} (cmp exited ${same})" >&2; exit 2 ;;
esac

if [[ ${write} -eq 1 ]]; then
  cp "${generated}" "${ROOT}/${SPEC}" || {
    echo "openapi-check: FAILED CLOSED, could not write ${SPEC}" >&2
    exit 2
  }
  cmp -s "${ROOT}/${SPEC}" "${generated}" || {
    echo "openapi-check: FAILED CLOSED, ${SPEC} does not hold the generated spec after the write" >&2
    exit 2
  }
  echo "openapi-check: WROTE ${SPEC} (commit it)" >&2
  exit 0
fi

# diff exits 1 when the files differ, which is expected here; 2 is an error.
drc=0
diff -u --label "${SPEC} (committed)" --label "${SPEC} (generated)" "${ROOT}/${SPEC}" "${generated}" || drc=$?
if [[ ${drc} -gt 1 ]]; then
  echo "openapi-check: FAILED CLOSED, could not diff ${SPEC} (diff exited ${drc})" >&2
  exit 2
fi
echo "openapi-check: FAILED, ${SPEC} is out of date with proto/ at the versions.env pins; run make openapi and commit it" >&2
exit 1
