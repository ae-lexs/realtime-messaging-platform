#!/usr/bin/env bash
# Tests for the temp-path helper scripts/lib/tmp.sh and every RMP script and
# suite that creates a temp path (#105; the helper and its contract come from
# ae-lexs/ai-software-factory#68, standard:
# https://github.com/ae-lexs/ai-software-factory/blob/main/standards/hooks-and-checks.md).
# Before #105, nine places made a temp folder with a temp call nested in cd's
# arguments: when the call failed, bash 3.2 ran cd "" as a no-op and the cleanup
# trap removed the folder the script was started from.
#
# 1. The helper's own checks (ported from the factory's suite): a stub that
#    fails, or prints an empty path, ".", "/", $HOME, an existing folder, a
#    symlink, or a path outside PARENT, makes it exit 2 with nothing set; the
#    good paths set the variable.
# 2. Every target (the scripts and the suites) is run with a temp command that
#    always fails (and a docker that always fails, so nothing reaches a
#    container), from a sentinel folder holding one marker file. It must exit
#    non-zero, say "tmp: FAILED CLOSED", and leave the sentinel as it was. A
#    target that doesn't source the helper fails without being run: running
#    the old code that way is what deletes the start folder.
#
# The temp command's name is never written whole here: only the helper may
# name it. Usage: scripts/tests/tmp.test.sh
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT
MK="mk""temp" TD="tmp_""dir" TF="tmp_""file"
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL $*"; }
# The names in folder $1, space-separated (dotfiles too), without ls.
entries() { local e out=""; for e in "$1"/* "$1"/.[!.]* "$1"/..?*; do [[ -e "${e}" || -L "${e}" ]] && out+="${e##*/} "; done; printf '%s' "${out% }"; }

# A bin folder whose temp command runs BODY (sh).
stub() { # name body
  mkdir -p "${T}/bin-$1"; printf '#!/bin/sh\n%s\n' "$2" >"${T}/bin-$1/${MK}"; chmod +x "${T}/bin-$1/${MK}"
  printf '%s' "${T}/bin-$1"
}

# ---- 1. the helper
# Each refusal is checked for its reason (WANT), so a case can't pass because
# another check fired first (review attempt 1, F2). The temp command only
# proposes a name; the stubs propose bad ones.
mkdir -p "${T}/parent/existing" "${T}/elsewhere" "${T}/target"; echo x >"${T}/parent/full"; : >"${T}/parent/empty"
ln -s "${T}/target" "${T}/parent/link"
P="$(cd "${T}/parent" && pwd -P)"
before="$(entries "${P}")"
helper_refuses() { # name mode stub-body want
  local b; b="$(stub "$1" "$3")"
  out="$(cd "${T}" && PATH="${b}:${PATH}" bash -c '. "$1" || exit 9; tmp_'"$2"' V "$2"; echo "reached V=[${V}]"' _ "${HERE}/lib/tmp.sh" "${P}" 2>&1)"; rc=$?
  if [[ ${rc} -eq 2 && "${out}" == *"tmp: FAILED CLOSED"*"$4"* && "${out}" != *reached* ]]; then ok; else bad "helper $2, $1: want exit 2 with '$4' (rc=${rc}): ${out}"; fi
}
for mode in dir file; do
  helper_refuses fails    "${mode}" 'exit 1'                     "failed in"
  helper_refuses empty    "${mode}" 'echo ""'                    "not an absolute path"
  helper_refuses dot      "${mode}" 'echo .'                     "not an absolute path"
  helper_refuses root     "${mode}" 'echo /'                     "is not directly in"
  helper_refuses home     "${mode}" "echo \"${HOME}\""           "is not directly in"
  helper_refuses outside  "${mode}" "echo \"${T}/elsewhere/n\""  "is not directly in"
  helper_refuses dotdot   "${mode}" "echo \"${P}/..\""           "not a plain name"
  # Newness by construction: an existing path in PARENT is refused because it exists.
  helper_refuses link     "${mode}" "echo \"${P}/link\""         "already exists"
  helper_refuses folder   "${mode}" "echo \"${P}/existing\""     "already exists"
  helper_refuses emptyf   "${mode}" "echo \"${P}/empty\""        "already exists"
  helper_refuses full     "${mode}" "echo \"${P}/full\""         "already exists"
done
if [[ "$(entries "${P}")" == "${before}" && -s "${P}/full" && -z "$(entries "${T}/target")" ]]; then ok; else bad "a refusal changed PARENT: [$(entries "${P}")] vs [${before}]"; fi

# I1 (review attempt 2): the file mode accepts only a new, regular, non-symlink,
# empty file. set -C refuses only an existing regular file, so a proposed name
# that is already a symlink to /dev/null or a FIFO used to come back as success.
# Each is refused, and left as it was: the helper didn't create it.
mkdir -p "${T}/i1"; I1="$(cd "${T}/i1" && pwd -P)"
ln -s /dev/null "${I1}/devnull"; mkfifo "${I1}/fifo"
i1_refuses() { # name path want-type
  local b; b="$(stub "i1-$1" "echo \"$2\"")"
  out="$(cd "${T}" && PATH="${b}:${PATH}" bash -c '. "$1" || exit 9; "$3" V "$2"; echo "reached V=[${V}]"' _ "${HERE}/lib/tmp.sh" "${I1}" "${TF}" 2>&1)"; rc=$?
  if [[ ${rc} -eq 2 && "${out}" == *"tmp: FAILED CLOSED"*"not a new regular empty file"* && "${out}" != *reached* ]]; then ok; else bad "file mode accepts an existing $1 (rc=${rc}): ${out}"; fi
  if [[ "$3" == link ]]; then
    if [[ -L "$2" && "$(readlink "$2")" == /dev/null ]]; then ok; else bad "the existing $1 was changed or removed"; fi
  else
    if [[ -p "$2" ]]; then ok; else bad "the existing $1 was changed or removed"; fi
  fi
}
i1_refuses symlink-to-dev-null "${I1}/devnull" link
# A reader keeps the old code's blocking open from hanging this suite: it then
# succeeds, which is the bug. The reader is stopped either way.
cat "${I1}/fifo" >/dev/null 2>&1 & reader=$!
i1_refuses fifo                "${I1}/fifo"    fifo
kill "${reader}" 2>/dev/null; wait "${reader}" 2>/dev/null
if [[ "$(entries "${I1}")" == "devnull fifo" ]]; then ok; else bad "I1: PARENT changed: [$(entries "${I1}")]"; fi

# F1: the variable is read back. A readonly one fails, and the path the helper
# created is removed first (D3, F3). A name with the helper's prefix is refused;
# a name that was a local before the prefix (out, here) now works.
for mode in dir file; do
  mkdir -p "${T}/ro-${mode}"
  out="$(bash -c '. "$1" || exit 9; readonly R=x; tmp_'"${mode}"' R "$2"; echo reached' _ "${HERE}/lib/tmp.sh" "${T}/ro-${mode}" 2>&1)"; rc=$?
  if [[ ${rc} -eq 2 && "${out}" == *"could not set R"* && "${out}" != *reached* && -z "$(entries "${T}/ro-${mode}")" ]]; then ok
  else bad "readonly variable, ${mode}: rc=${rc}, left [$(entries "${T}/ro-${mode}")]: ${out}"; fi
done
out="$(bash -c '. "$1" || exit 9; "$2" __tmp_path; echo reached' _ "${HERE}/lib/tmp.sh" "${TD}" 2>&1)"; rc=$?
if [[ ${rc} -eq 2 && "${out}" == *"own prefix"* ]]; then ok; else bad "a __tmp_ variable name is accepted (rc=${rc}): ${out}"; fi
for v in out here mode var parent; do
  if got="$(bash -c '. "$1" || exit 9; "$2" "$3"; [[ -d "${!3}" ]] && printf %s "${!3}"; rmdir "${!3}"' _ "${HERE}/lib/tmp.sh" "${TD}" "${v}")" && [[ "${got}" == /* ]]; then ok; else bad "variable named ${v} not set"; fi
done

# The current folder through a symlinked parent (Alexis, point 2): <real>/x as
# the current folder, the parent given through a symlink. It exists, so it is
# refused whatever spelling the temp command proposes.
refuses_cwd() { # name mode cwd parent printed want
  local b; b="$(stub "$1" "echo \"$5\"")"
  out="$(cd "$3" && PATH="${b}:${PATH}" bash -c '. "$1" || exit 9; tmp_'"$2"' V "$2"; echo "reached V=[${V}]"' _ "${HERE}/lib/tmp.sh" "$4" 2>&1)"; rc=$?
  if [[ ${rc} -eq 2 && "${out}" == *"$6"* && "${out}" != *reached* ]]; then ok; else bad "helper $2 accepts the current folder: $1 (rc=${rc}): ${out}"; fi
}
mkdir -p "${T}/real/x"; ln -s "${T}/real" "${T}/via"; RX="$(cd "${T}/real/x" && pwd -P)"
refuses_cwd cwd-resolved   dir "${T}/real/x" "${T}/via" "${RX}"     "already exists"
refuses_cwd cwd-via-link   dir "${T}/real/x" "${T}/via" "${T}/via/x" "is not directly in"
# The case that bit: macOS /tmp is a symlink to /private/tmp.
if [[ -d /private/tmp && "$(cd /tmp && pwd -P)" == /private/tmp ]]; then
  tmp_dir X /tmp
  trap 'rm -rf "${T}" "${X}"' EXIT
  refuses_cwd cwd-private-tmp      dir "${X}" /tmp "${X}"             "already exists"
  refuses_cwd cwd-private-tmp-file file "${X}" /tmp "${X}"            "already exists"
  refuses_cwd cwd-tmp-spelling     dir "${X}" /tmp "/tmp/${X##*/}"    "is not directly in"
fi

# Good paths: a new empty folder under the temp root; a new empty file in PARENT.
if out="$(bash -c '. "$1" || exit 9; "$2" D; [[ -d "${D}" && -z "$(find "${D}" -mindepth 1 -print -quit)" ]] && printf %s "${D}"; rmdir "${D}"' _ "${HERE}/lib/tmp.sh" "${TD}")" && [[ -n "${out}" ]]; then ok; else bad "the dir mode did not create a new empty folder"; fi
if out="$(bash -c '. "$1" || exit 9; "$3" F "$2"; [[ -f "${F}" && ! -s "${F}" && "${F%/*}" == "$2" ]] && printf %s "${F}"; rm -f "${F}"' _ "${HERE}/lib/tmp.sh" "${P}" "${TF}")" && [[ -n "${out}" ]]; then ok; else bad "the file mode did not create a new empty file in PARENT"; fi
if bash -c '. "$1" || exit 9; "$2" "bad name"' _ "${HERE}/lib/tmp.sh" "${TD}" >/dev/null 2>&1; [[ $? -eq 2 ]]; then ok; else bad "helper accepts a bad variable name"; fi


# ---- 2. every target, with a temp command that always fails
FAILB="$(stub fail 'echo "denied" >&2; exit 1')"
printf '#!/bin/sh\necho "docker: stubbed out by tmp.test.sh" >&2\nexit 1\n' >"${FAILB}/docker"; chmod +x "${FAILB}/docker"
mkdir -p "${T}/in"; printf 'ae-lexs\n' >"${T}/in/assignees"; printf 'fix: a title\n' >"${T}/in/title"; printf 'body\n' >"${T}/in/body"
n=0
target() { # file -- command...
  local file="$1"; shift 2; n=$((n+1))
  if ! grep -qE '^\. "\$\{BASH_SOURCE%/\*\}/(\.\./)?lib/tmp\.sh" \|\| exit 2([[:space:]]+#.*)?$' "${file}"; then
    bad "${file#"${HERE}/"}: does not source lib/tmp.sh (not run)"; return
  fi
  local s="${T}/sentinel-${n}"; mkdir -p "${s}"; : >"${s}/marker"
  ( cd "${s}" && PATH="${FAILB}:${PATH}" "$@" ) >"${T}/log-${n}" 2>&1 </dev/null; rc=$?
  if [[ ${rc} -ne 0 ]] && grep -q 'tmp: FAILED CLOSED' "${T}/log-${n}" && [[ "$(entries "${s}")" == marker ]]; then ok
  else bad "${file#"${HERE}/"} (rc=${rc}, sentinel: $(entries "${s}")): $(tail -n 2 "${T}/log-${n}" | tr '\n' ' ')"; fi
}
S="${HERE}"
# adr-amendment-check reaches its temp folder only when a .md changed under
# docs/adr in the range: a fixture repo with one such commit, so a shallow CI
# checkout works too.
A="${T}/adr-repo"
if ! { git init -q "${A}" && mkdir -p "${A}/docs/adr" \
  && git -C "${A}" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m base \
  && echo "# ADR" >"${A}/docs/adr/ADR-001.md" && git -C "${A}" add docs/adr \
  && git -C "${A}" -c user.name=t -c user.email=t@example.invalid commit -q -m adr; }; then
  echo "tmp.test: cannot set up the ADR fixture repo" >&2; exit 2
fi
target "${S}/adr-amendment-check.sh" -- env GIT_DIR="${A}/.git" "${S}/adr-amendment-check.sh" HEAD^ HEAD
target "${S}/arch-check.sh"          -- "${S}/arch-check.sh"
target "${S}/assignee-check.sh"      -- "${S}/assignee-check.sh" "${T}/in/assignees"
target "${S}/auth-keys.sh"           -- env PROJECT_ID=tmp-test "${S}/auth-keys.sh"
target "${S}/branch-name-check.sh"   -- "${S}/branch-name-check.sh" fix/1-a-branch
git init -q "${T}/g"
target "${S}/env-inventory.sh"      -- env IN_TOOLBOX=1 PROJECT_ID=tmp-test BILLING_ACCOUNT_ID=x "${S}/env-inventory.sh" live
target "${S}/gitleaks-scan.sh"       -- env GIT_DIR="${T}/g/.git" GIT_WORK_TREE=. "${S}/gitleaks-scan.sh" staged
target "${S}/govulncheck.sh"         -- "${S}/govulncheck.sh"
target "${S}/openapi-check.sh"       -- "${S}/openapi-check.sh"
target "${S}/pr-body-check.sh"       -- "${S}/pr-body-check.sh" "${T}/in/body"
target "${S}/pr-title-check.sh"      -- "${S}/pr-title-check.sh" "${T}/in/title"
target "${S}/shared-drift-check.sh"  -- "${S}/shared-drift-check.sh"
for t in "${S}"/tests/*.test.sh; do
  [[ "${t##*/}" == tmp.test.sh ]] && continue
  grep -q -e "${MK}" -e 'lib/tmp.sh' "${t}" || continue
  target "${t}" -- bash "${t}"
done

# Exactly one target per migrated file: every tracked file under scripts/ that
# sources the helper, except this suite.
# A listing that fails is a refusal, never zero files (K1).
files="$(git -C "${HERE}/.." ls-files -- scripts)" && [[ -n "${files}" ]] \
  || { echo "tmp.test: cannot list the tracked files under scripts/" >&2; exit 2; }
want="$(grep -v -e '^scripts/tests/tmp.test.sh$' <<<"${files}" \
  | while IFS= read -r f; do grep -qE '^\. "\$\{BASH_SOURCE%/\*\}/(\.\./)?lib/tmp\.sh" \|\| exit 2([[:space:]]+#.*)?$' "${HERE}/../${f}" && echo "${f}"; done | wc -l | tr -d ' ')"
if [[ ${n} -eq ${want} ]]; then ok; else bad "ran ${n} targets; the files that source the helper are ${want}"; fi

echo "tmp: ${pass} passed, ${fail} failed (${n} targets)"
[[ ${fail} -eq 0 ]]
