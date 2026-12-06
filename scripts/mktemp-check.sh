#!/usr/bin/env bash
# shared-from: ae-lexs/ai-software-factory@668d37f2ded8c37d7f787db0271e00ab83fd72f3 scripts/mktemp-check.sh
# A coarse lint check for temp paths (factory#68, the factory's
# standards/hooks-and-checks.md; Alexis, 2026-11-29, factory#68 D2 and F4). It is a heuristic: the guarantee is
# scripts/tests/tmp.test.sh, which runs every caller with a failing temp command.
# In every tracked shell file other than scripts/lib/tmp.sh:
#   - the system temp command's name fails anywhere on a line: code, strings,
#     comments and defaults alike (reword a comment instead). The one exception
#     is this check's own name, the token "<name>-check";
#   - a line that names tmp_dir or tmp_file outside a comment line must be one
#     plain call alone on that line: `tmp_dir VAR [PARENT]`, with no ; & | or
#     backtick, not continued with a trailing backslash, and not continuing one.
#     So $(tmp_, `tmp_, | tmp_ and continued lines all fail.
# Shell files are the tracked files whose first line is a sh or bash shebang,
# as in the factory's scripts/shellcheck-baseline.sh. No baseline: zero findings allowed.
# Run by the repo's lint target (or its CI job) after ShellCheck.
# Exit 0: clean. Exit 1: findings, one `file:line: why` each. Exit 2: usage, or
# the root is not a git work tree.
#
# Usage: scripts/mktemp-check.sh [--root DIR]
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
usage() { sed -n '/^# Usage:/,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//' >&2; exit 2; }

root="${HERE}/.."
while [[ $# -gt 0 ]]; do
  case "$1" in
    --root) [[ $# -ge 2 ]] || usage; root="$2"; shift 2 ;;
    *) usage ;;
  esac
done
git -C "${root}" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
  || { echo "mktemp-check: ${root} is not a git work tree" >&2; exit 2; }
root="$(cd "${root}" && pwd -P)"
HELPER="scripts/lib/tmp.sh"

found=0
while IFS= read -r -d '' f; do
  [[ "${f}" == "${HELPER}" ]] && continue
  [[ -f "${root}/${f}" ]] || continue
  head -n 1 "${root}/${f}" | grep -qE '^#!.*(/|env )(ba)?sh([[:space:]]|$)' || continue
  # The word is built, so this file passes its own check.
  out="$(awk -v F="${f}" -v W="mk""temp" '
    { line = $0; gsub(W "-check", "", line) }
    index(line, W) { print F ":" NR ": names the temp command outside scripts/lib/tmp.sh (code, string or comment)"; prev = $0; next }
    $0 ~ /^[[:space:]]*#/ { prev = $0; next }
    $0 ~ /(^|[^A-Za-z0-9_])tmp_(dir|file)([^A-Za-z0-9_]|$)/ {
      ok = ($0 ~ /^[[:space:]]*tmp_(dir|file)[[:space:]]+[A-Za-z_][A-Za-z0-9_]*([[:space:]]+[^;&|`\\[:space:]][^;&|`\\]*)?[[:space:]]*$/) && (prev !~ /\\$/)
      if (!ok) print F ":" NR ": a helper call must be one plain call alone on its line (no $( ), backticks, pipeline, ; or line continuation)"
    }
    { prev = $0 }
  ' "${root}/${f}")"
  if [[ -n "${out}" ]]; then printf '%s\n' "${out}"; found=1; fi
done < <(git -C "${root}" ls-files -z)

if [[ ${found} -ne 0 ]]; then
  echo "mktemp-check: FAILED. Create temp paths only through the helper ${HELPER}, one plain call per line (factory#68)" >&2
  exit 1
fi
echo "mktemp-check: clean"
