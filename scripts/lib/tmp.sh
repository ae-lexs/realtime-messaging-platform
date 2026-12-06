# shared-from: ae-lexs/ai-software-factory@668d37f2ded8c37d7f787db0271e00ab83fd72f3 scripts/lib/tmp.sh
# shellcheck shell=bash
# Temp paths for every factory script and suite (factory#68, standards/hooks-and-checks.md).
# The only file that may name the system temp command (scripts/mktemp-check.sh).
#
#   . "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2      (../lib/tmp.sh from scripts/tests/)
#   tmp_dir  VAR [PARENT]   a new empty folder; PARENT defaults to ${TMPDIR:-/tmp}
#                           and must be under it or under /tmp
#   tmp_file VAR [PARENT]   a new empty regular file; PARENT defaults to the temp
#                           root, and may be any existing folder (factory#68 D3: manifest.sh
#                           writes beside the manifest, so its mv is a rename)
#
# Each call stands alone on its own line, as a plain command: never inside
# $( ), backticks or a pipeline (Alexis, 2026-11-29, factory#68 D1). Set the cleanup trap
# on the next line, after it returns.
#
# New by construction (factory#68 F2): mktemp -u only proposes a name; the helper creates
# the path itself, with mkdir (fails if it exists) or under set -C (noclobber),
# so it never accepts a path that was already there. The returned path is the
# resolved parent plus that name, so Docker can mount it (macOS /var).
#
# On any failure it prints "tmp: FAILED CLOSED. <why>" and runs exit 2, which
# ends a subshell too, so a caller under || or if never goes on with an empty
# or wrong path. A path it created before failing is removed first (factory#68 D3, F3).
# It sets VAR with printf -v and reads it back (factory#68 F1); its own names start with
# __tmp_, and a VAR with that prefix is refused.

__tmp_fail() { echo "tmp: FAILED CLOSED. $*" >&2; exit 2; }

__tmp_make() { # dir|file VAR [PARENT]
  local __tmp_mode="$1" __tmp_var="$2" __tmp_parent="${3:-}" __tmp_root __tmp_rparent __tmp_name __tmp_path __tmp_r1 __tmp_r2
  [[ "${__tmp_var}" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || __tmp_fail "bad variable name '${__tmp_var}'"
  [[ "${__tmp_var}" != __tmp_* ]] || __tmp_fail "variable name '${__tmp_var}' uses the helper's own prefix __tmp_"
  __tmp_root="${TMPDIR:-/tmp}"
  [[ -n "${__tmp_parent}" ]] || __tmp_parent="${__tmp_root}"
  [[ -d "${__tmp_parent}" ]] || __tmp_fail "parent '${__tmp_parent}' is not a folder"
  __tmp_rparent="$(cd "${__tmp_parent}" && pwd -P)" || __tmp_fail "cannot resolve parent '${__tmp_parent}'"
  [[ "${__tmp_rparent}" == /* ]] || __tmp_fail "cannot resolve parent '${__tmp_parent}'"
  if [[ "${__tmp_mode}" == dir ]]; then
    __tmp_r1="$(cd "${__tmp_root}" 2>/dev/null && pwd -P)" || __tmp_r1=""
    __tmp_r2="$(cd /tmp 2>/dev/null && pwd -P)" || __tmp_r2=""
    [[ ( -n "${__tmp_r1}" && ( "${__tmp_rparent}" == "${__tmp_r1}" || "${__tmp_rparent}" == "${__tmp_r1}"/* ) ) \
       || ( -n "${__tmp_r2}" && ( "${__tmp_rparent}" == "${__tmp_r2}" || "${__tmp_rparent}" == "${__tmp_r2}"/* ) ) ]] \
      || __tmp_fail "parent '${__tmp_rparent}' is not under the temp root"
  fi
  # A proposed name only (-u creates nothing); the path is created below.
  __tmp_name="$(mktemp -u "${__tmp_rparent}/factory.XXXXXXXX")" || __tmp_fail "mktemp -u failed in '${__tmp_rparent}'"
  [[ -n "${__tmp_name}" && "${__tmp_name}" == /* ]] || __tmp_fail "mktemp gave '${__tmp_name}', not an absolute path"
  [[ "${__tmp_name%/*}" == "${__tmp_rparent}" ]] || __tmp_fail "'${__tmp_name}' is not directly in '${__tmp_rparent}'"
  __tmp_path="${__tmp_rparent}/${__tmp_name##*/}"
  [[ "${__tmp_name##*/}" =~ ^[A-Za-z0-9._-]+$ && "${__tmp_name##*/}" != . && "${__tmp_name##*/}" != .. ]] \
    || __tmp_fail "mktemp gave '${__tmp_name}', not a plain name"
  if [[ "${__tmp_mode}" == dir ]]; then
    mkdir -m 700 "${__tmp_path}" 2>/dev/null || __tmp_fail "'${__tmp_path}' already exists or can't be created"
  else
    # factory#68 I1: set -C refuses only an existing regular file, and opening an existing
    # FIFO for writing blocks. So refuse any existing name first (symlink, FIFO,
    # device), then create, then accept only a regular, non-symlink, empty file.
    # The threat model is our own bugs, not an attacker (standards/hooks-and-checks.md).
    if [[ -e "${__tmp_path}" || -L "${__tmp_path}" ]]; then
      __tmp_fail "'${__tmp_path}' already exists: not a new regular empty file"
    fi
    ( umask 077; set -C; : >"${__tmp_path}" ) 2>/dev/null || __tmp_fail "'${__tmp_path}' already exists or can't be created"
    if [[ -L "${__tmp_path}" || ! -f "${__tmp_path}" || -s "${__tmp_path}" ]]; then
      # Remove it only if it is a regular file, which set -C just created; a
      # symlink, FIFO or device was not created here and is left as it is.
      if [[ -f "${__tmp_path}" && ! -L "${__tmp_path}" ]]; then rm -f "${__tmp_path}"; fi
      __tmp_fail "'${__tmp_path}' is not a new regular empty file"
    fi
  fi
  # From here on the path is ours: remove it before failing (factory#68 D3).
  if ! printf -v "${__tmp_var}" '%s' "${__tmp_path}" 2>/dev/null || [[ "${!__tmp_var}" != "${__tmp_path}" ]]; then
    if [[ "${__tmp_mode}" == dir ]]; then rmdir "${__tmp_path}"; else rm -f "${__tmp_path}"; fi
    __tmp_fail "could not set ${__tmp_var} (readonly?); '${__tmp_path}' removed"
  fi
}

tmp_dir()  { [[ $# -ge 1 && $# -le 2 ]] || __tmp_fail "usage: tmp_dir VAR [PARENT]";  __tmp_make dir "$@"; }
tmp_file() { [[ $# -ge 1 && $# -le 2 ]] || __tmp_fail "usage: tmp_file VAR [PARENT]"; __tmp_make file "$@"; }
