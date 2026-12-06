# shellcheck shell=bash
# Tool versions from versions.env (#113): parsed, never sourced, so the file
# can't run code in a script that reads it. RMP's own helper, not a shared copy.
#
#   . "${BASH_SOURCE%/*}/lib/versions.sh" || exit 2
#   X="$(version FILE X)" || exit 2
#
# version FILE NAME prints NAME's value from FILE, a line NAME=value where the
# value is only letters, digits and . _ + - (the shape scripts/pin-check.sh
# accepts). A missing or unreadable FILE, or no such line, prints a refusal on
# stderr and returns 2 (K1).
version() {
  local file=$1 name=$2 line
  if [[ ! -f "${file}" || ! -r "${file}" ]]; then
    echo "versions: FAILED CLOSED. can't read ${file}" >&2
    return 2
  fi
  line="$(grep -E "^${name}=[A-Za-z0-9._+-]+$" "${file}" | head -n 1)" || true
  if [[ -z "${line}" ]]; then
    echo "versions: FAILED CLOSED. no ${name}=<version> line in ${file}" >&2
    return 2
  fi
  printf '%s\n' "${line#*=}"
}
