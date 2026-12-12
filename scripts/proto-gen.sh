#!/usr/bin/env bash
# Generate the Go proto stubs (gen/) for a build from this working tree (#145).
#
# gen/ is not committed (.gitignore), and every image build compiles against
# it, so a fresh worktree can't build an image until it exists. CI generates it
# before each build (ci.yaml, "Generate proto stubs"); make deploy runs this
# script first, for the same reason.
#
# It runs `buf generate --clean` with the default template (proto/buf.gen.yaml:
# the Go plugins, out ../gen) in the toolbox. --clean deletes gen/ first, so a
# stub left from a proto since removed or renamed never survives into a build,
# and every *.pb.go counted below is this run's. Never `buf dep update`, which
# rewrites the committed proto/buf.lock (CONTRIBUTING.md), and never the
# OpenAPI template, whose output is committed (make openapi).
#
# Exit 0: gen/messaging/v1/ holds generated Go and no tracked file changed, by
# status or by content (a file already modified locally counts too).
# Exit 2 (fails closed), with the reason: the toolbox run failed; it left no
# non-empty *.pb.go in gen/messaging/v1/; a tracked file changed; git status
# or git diff can't be read; any argument.
# Usage: scripts/proto-gen.sh
set -uo pipefail

refuse() {
  echo "proto-gen: FAILED CLOSED, $*" >&2
  exit 2
}
[[ $# -eq 0 ]] || { echo "proto-gen: usage: scripts/proto-gen.sh (got: $*)" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)" || refuse "could not resolve the script directory"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd -P)" || refuse "could not resolve the repo root"
cd "${ROOT}" || refuse "could not cd to ${ROOT}"

# Tracked files only: gen/ is ignored, and untracked files are not ours to judge.
# The status lines alone miss a second change to a file already modified, so
# the state also holds a hash of the tracked content against HEAD.
tracked_state() {
  local status hash
  status="$(git status --porcelain --untracked-files=no)" || return 1
  hash="$(git diff HEAD --binary --no-ext-diff --no-textconv | git hash-object --stdin)" || return 1
  printf '%s\ncontent %s\n' "${status}" "${hash}"
}
before="$(tracked_state)" || refuse "could not read git status or git diff in ${ROOT}"

rc=0
docker compose run --rm -T toolbox sh -c "cd proto && buf generate --clean" >&2 || rc=$?
[[ ${rc} -eq 0 ]] || refuse "the toolbox run of buf generate exited ${rc} (see above)"

after="$(tracked_state)" || refuse "could not read git status or git diff in ${ROOT} after generating"
if [[ "${before}" != "${after}" ]]; then
  refuse "buf generate changed tracked files (it must write only gen/):
$(diff <(printf '%s\n' "${before}") <(printf '%s\n' "${after}"))"
fi

stubs=0
for f in gen/messaging/v1/*.pb.go; do
  [[ -s "${f}" ]] && stubs=$((stubs + 1))
done
[[ ${stubs} -gt 0 ]] || refuse "no generated Go in gen/messaging/v1/ after buf generate (check proto/buf.gen.yaml and the toolbox image)"

echo "proto-gen: OK (${stubs} .pb.go files in gen/messaging/v1/)" >&2
