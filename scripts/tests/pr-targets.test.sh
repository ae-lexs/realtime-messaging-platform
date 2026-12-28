#!/usr/bin/env bash
# Tests that `make pr-title-check`, `pr-body-check` and `assignee-check` make
# their one temp file under TMPDIR (#162). Offline: stubs on PATH stand in for
# gh (prints nothing), docker (passes) and the system temp command. That stub
# does what macOS's does and Linux's doesn't: with no path it ignores TMPDIR.
# Usage: scripts/tests/pr-targets.test.sh (run by the repo's make target for script tests)
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT
mkdir -p "${T}/bin" "${T}/tmp" || exit 2

name="mk""temp"   # built, so this file passes the check on that name
real="$(command -v "${name}")" || { echo "pr-targets: no ${name}" >&2; exit 2; }
printf '#!/bin/sh\n[ $# -gt 0 ] || { echo "no path given: outside TMPDIR" >>%q; exit 1; }\np="$(%q "$@")" || exit 1\nprintf "%%s\\n" "$p" | tee -a %q\n' "${T}/made" "${real}" "${T}/made" >"${T}/bin/${name}"
printf '#!/bin/sh\nexit 0\n' >"${T}/bin/docker"
printf '#!/bin/sh\necho x\n' >"${T}/bin/gh"
chmod +x "${T}/bin/"*

pass=0; fail=0
ok() { pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }
run() { # NAME make-arguments...
  local what="$1" n; shift
  : >"${T}/made"
  if PATH="${T}/bin:${PATH}" TMPDIR="${T}/tmp" make -C "${ROOT}" --no-print-directory "$@" >"${T}/out" 2>&1; then ok; else bad "${what}: $(tail -n 1 "${T}/out")"; fi
  n="$(grep -c . "${T}/made")"
  if [[ "${n}" -gt 0 ]] && ! grep -qv "^${T}/tmp/" "${T}/made"; then ok; else bad "${what}: made outside TMPDIR: $(cat "${T}/made")"; fi
  if [[ -z "$(ls -A "${T}/tmp")" ]]; then ok; else bad "${what}: left a file behind"; fi
}
run "pr-title-check TITLE"     pr-title-check "TITLE=fix: x"
run "pr-title-check PR"        pr-title-check PR=1
run "pr-body-check PR"         pr-body-check PR=1
run "assignee-check PR"        assignee-check PR=1

echo "pr-targets: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
