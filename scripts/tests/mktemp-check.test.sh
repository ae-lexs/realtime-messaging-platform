#!/usr/bin/env bash
# Tests for scripts/mktemp-check.sh (#116), RMP's shared copy of the
# factory's coarse lint check (ae-lexs/ai-software-factory#68, D2 and F4;
# adapted from the factory's suite at 668d37f, RMP's own file, not a shared copy): the temp command's name nowhere outside the helper
# scripts/lib/tmp.sh (code, strings, comments, defaults), and every helper call
# alone on its line as a plain command. Fixture repos only: each must-fail case
# alone in a repo with a valid helper, then all must-pass cases together, then
# this repo. The names are built, never written whole, so this file passes the
# check it tests. Usage: scripts/tests/mktemp-check.test.sh
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
ROOT="$(cd "${HERE}/.." && pwd -P)"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
MK="mk""temp" TD="tmp_""dir" TF="tmp_""file"
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL $*"; }

n=0
repo() { # name: a fixture repo with the helper; prints its path
  n=$((n+1)); local r="${T}/r${n}-$1"
  mkdir -p "${r}/scripts/lib"; git -C "${r}" init -q
# shellcheck disable=SC2016  # shell text written literally into the fixture
  printf '# shellcheck shell=bash\nx="$(%s -d)"\n' "${MK}" >"${r}/scripts/lib/tmp.sh"
  printf '%s' "${r}"
}
add() { # repo file content
  mkdir -p "$(dirname "$1/$2")"; printf '%s\n' "$3" >"$1/$2"; git -C "$1" add -A
}
check() { "${HERE}/mktemp-check.sh" --root "$1" >"${T}/out" 2>&1; }

# Must fail: one case per repo. LINE is the line the check must name.
must_fail() { # name content [line]
  local r; r="$(repo "$1")"; add "${r}" scripts/x.sh "$(printf '#!/usr/bin/env bash\n%s' "$2")"
  check "${r}"; rc=$?
  if [[ ${rc} -eq 1 ]] && grep -q "scripts/x.sh:${3:-2}:" "${T}/out"; then ok; else bad "must fail: $1 (rc=${rc}): $(cat "${T}/out")"; fi
}
# The temp command's name, anywhere.
must_fail nested         "T=\"\$(cd \"\$(${MK} -d)\" && pwd -P)\""
must_fail bare           "T=\"\$(${MK} -d)\""
must_fail file           "f=\"\$(${MK})\" || exit 2"
must_fail hash-in-string "echo \"see #68\"; T=\"\$(${MK} -d)\""
must_fail default        "T=\"\$(\${MKT:-${MK}} -d)\""
must_fail comment        "# a ${MK} call is not allowed here"
must_fail trailing-cmt   "echo hi   # was ${MK}"
must_fail word-in-string "echo \"use ${MK}\""
# Helper calls: one plain call alone on its line.
must_fail helper-cs        "T=\"\$(${TD} T)\""
must_fail helper-nested-cs "x=\"\$(cd \"\$(pwd)\" && ${TD} T)\""
must_fail helper-bt        "T=\`${TF} T\`"
must_fail helper-pipe-in   "echo x | ${TD} T"
must_fail helper-pipe-out  "${TF} F | cat"
must_fail helper-semicolon "${TD} T; trap 'rm -rf \"\${T}\"' EXIT"
must_fail helper-and       "${TD} T && echo ok"
must_fail helper-or        "${TD} T || exit 1"
must_fail helper-bg        "${TD} T &"
must_fail helper-subshell  "( ${TD} T )"
# shellcheck disable=SC2016  # shell text written literally into the fixture
must_fail helper-continued "$(printf '%s T \\\n  "${P}"' "${TD}")"
must_fail helper-continues "$(printf 'echo \\\n%s T' "${TD}")" 3

# A sh script is a shell file too.
r="$(repo sh)"; add "${r}" bin/y "$(printf '#!/bin/sh\n%s -d' "${MK}")"
if check "${r}"; [[ $? -eq 1 ]]; then ok; else bad "must fail: a #!/bin/sh file: $(cat "${T}/out")"; fi

# Must pass, all in one repo: the helper itself, plain calls alone on a line
# (with a parent, indented, a trailing comment), the check's own name, a word
# that only contains the helper's name, comment lines naming the helper, and a
# non-shell file.
r="$(repo pass)"
# shellcheck disable=SC2016  # shell text written literally into the fixture
add "${r}" scripts/a.sh "$(printf '#!/usr/bin/env bash\n# %s and %s are the helper\n. "${BASH_SOURCE%%/*}/lib/tmp.sh" || exit 2\n%s T\ntrap '"'"'rm -rf "${T}"'"'"' EXIT\n  %s F "${T}"   # a file\n%s F2 "$(dirname "${T}")"\necho %s-check ran; echo my%sx' "${TD}" "${TF}" "${TD}" "${TF}" "${TF}" "${MK}" "${TD}")"
add "${r}" docs/notes.md "Call ${MK} -d."
if check "${r}"; rc=$?; [[ ${rc} -eq 0 ]]; then ok; else bad "must pass (rc=${rc}): $(cat "${T}/out")"; fi

# Usage, and a root that isn't a repo.
if "${HERE}/mktemp-check.sh" --bogus >/dev/null 2>&1; [[ $? -eq 2 ]]; then ok; else bad "usage error is not exit 2"; fi
if mkdir -p "${T}/norepo"; "${HERE}/mktemp-check.sh" --root "${T}/norepo" >/dev/null 2>&1; [[ $? -eq 2 ]]; then ok; else bad "a root that isn't a repo is not exit 2"; fi

# This repo passes.
"${HERE}/mktemp-check.sh" --root "${ROOT}" >"${T}/out" 2>&1; rc=$?
if [[ ${rc} -eq 0 ]]; then ok; else bad "this repo (rc=${rc}): $(head -n 5 "${T}/out")"; fi

echo "mktemp-check: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
