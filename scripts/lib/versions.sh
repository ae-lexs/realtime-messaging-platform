# shellcheck shell=bash
# Tool versions from versions.env (#113): parsed, never sourced, so the file
# can't run code in a script that reads it. RMP's own helper, not a shared copy.
#
#   . "${BASH_SOURCE%/*}/lib/versions.sh" || exit 2
#   X="$(version FILE X)" || exit 2
#
# version FILE NAME prints NAME's value from FILE, a line NAME=value where the
# value is only letters, digits and . _ + - (the shape scripts/pin-check.sh
# accepts). A missing or unreadable FILE, no such line, or NAME defined more
# than once (review F2), prints a refusal on stderr and returns 2 (K1).
version() {
  local file=$1 name=$2 l value="" count=0
  if [[ ! -f "${file}" || ! -r "${file}" ]]; then
    echo "versions: FAILED CLOSED. can't read ${file}" >&2
    return 2
  fi
  # Plain bash, no grep or sed: no external tool can fail and be misread as
  # "no such line" (#113, with #112's failing-tool cases).
  while IFS= read -r l || [[ -n "${l}" ]]; do
    [[ "${l}" == "${name}="* ]] || continue
    count=$((count + 1))
    value="${l#"${name}="}"
  done <"${file}" || {
    echo "versions: FAILED CLOSED. can't read ${file}" >&2
    return 2
  }
  if ((count > 1)); then
    echo "versions: FAILED CLOSED. ${name} is defined twice in ${file}" >&2
    return 2
  fi
  if ((count == 0)) || [[ ! "${value}" =~ ^[A-Za-z0-9._+-]+$ ]]; then
    echo "versions: FAILED CLOSED. no ${name}=<version> line in ${file}" >&2
    return 2
  fi
  printf '%s\n' "${value}"
}
