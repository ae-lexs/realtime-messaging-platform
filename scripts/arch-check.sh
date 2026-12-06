#!/usr/bin/env bash
# Layer check (#87). Fails when a package imports across the layer rules in
# arch-go.yml: domain must not import app, port or adapter; app must not import
# port or adapter; port must not import adapter; no service imports another
# service's packages; internal/events imports nothing internal (#87 D2 (b)).
# Standard: CONTRIBUTING.md §Dependency Rule.
#
# Usage: scripts/arch-check.sh
#   `make lint-arch` runs it; so do `make ci-local`, `make ci-fast` and CI's
#   Architecture job (#87 D3).
#
# arch-go is pinned (ARCH_GO_VERSION in versions.env, #87 D4, #113) and
# installed on every run in the golang:1.26-bookworm image, not taken from the
# toolbox. The image is a tag: Go's minor version is fixed, its patch
# release and the Debian layers move. The tree is mounted read-only and copied inside
# the container without .git and gen/, so the working tree is never written.
# arch-go reads imports from the source, so gen/ (not committed) isn't needed.
#
# Exit 0: every rule passes. Exit 1: a rule fails (arch-go names the rule and
# the package). Exit 2: the check could not run, or ran a number of rules other
# than EXPECTED_RULES: a config arch-go can't read gives "Total Rules: 0" (#87
# E1), a deleted rule gives fewer and an added one more, so each is a refusal,
# not a pass. Adding a rule to arch-go.yml means raising EXPECTED_RULES in the
# same change, on purpose (#87 review attempt 1). A rule whose `package`
# pattern matches no package (a misspelt pattern) is also exit 2 (#112): arch-go
# prints, under each rule's [PASS]/[FAIL] line, one "Package '...'" line per
# package it matched, so a rule with none was switched off. The report's rule
# lines must number Total Rules, or its format changed and the check refuses.
# Patterns under shouldNotDependsOn are not checked (#112 scope).
set -euo pipefail
# shellcheck source=scripts/lib/tmp.sh
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2

GO_IMAGE="golang:1.26-bookworm"
# arch-go.yml's dependenciesRules: the three layer rules, one no-cross-service
# rule per service (gateway, ingest, fanout, chatmgmt) and the events leaf rule.
EXPECTED_RULES=8
CACHE_VOLUME="rmp-arch-check-go-cache"   # module and build cache; a named volume, fresh on each CI runner

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd -P)"
# shellcheck source=scripts/lib/versions.sh
. "${SCRIPT_DIR}/lib/versions.sh" || exit 2
ARCH_GO_VERSION="$(version "${ROOT}/versions.env" ARCH_GO_VERSION)" || exit 2

if [[ $# -ne 0 ]]; then
  echo "arch-check: usage: scripts/arch-check.sh (got: $*)" >&2
  exit 2
fi
if [[ ! -f "${ROOT}/arch-go.yml" ]]; then
  echo "arch-check: FAILED CLOSED, ${ROOT}/arch-go.yml not found" >&2
  exit 2
fi

# One resolved directory, so Docker can mount it (macOS /var -> /private/var).
# The helper fails closed when it cannot make one (scripts/lib/tmp.sh, #105).
tmp_dir work
trap 'rm -rf "${work}"' EXIT

echo "arch-check: arch-go ${ARCH_GO_VERSION} in ${GO_IMAGE}" >&2
# The container writes /out/arch-go.log and /out/rc. Exit 3 from the container
# means the copy or the install failed, before arch-go ran.
rc=0
docker run --rm \
  -v "${ROOT}:/repo:ro" -v "${work}:/out" -v "${CACHE_VOLUME}:/root/go-cache" \
  -e GOMODCACHE=/root/go-cache/mod -e GOCACHE=/root/go-cache/build \
  "${GO_IMAGE}" bash -c '
    set -uo pipefail
    mkdir /src || exit 3
    tar -C /repo --exclude=./.git --exclude=./gen -cf - . | tar -C /src -xf - || exit 3
    go install "github.com/arch-go/arch-go@'"${ARCH_GO_VERSION}"'" || exit 3
    cd /src || exit 3
    arch-go >/out/arch-go.log 2>&1
    echo "$?" >/out/rc
  ' >&2 || rc=$?
if [[ ${rc} -ne 0 ]]; then
  echo "arch-check: FAILED CLOSED, the container exited ${rc} (copy or arch-go install; see above)" >&2
  exit 2
fi
if [[ ! -f "${work}/arch-go.log" || ! -f "${work}/rc" ]]; then
  echo "arch-check: FAILED CLOSED, arch-go left no output" >&2
  exit 2
fi
cat "${work}/arch-go.log"

arch_rc="$(cat "${work}/rc")"
# Every tool call below names its own failure and exits 2 (#112 review F1, N1):
# errexit alone would exit with the tool's status, and 1 means a broken rule.
rules="$(sed -n 's/^Total Rules:[[:space:]]*\([0-9][0-9]*\).*/\1/p' "${work}/arch-go.log" | head -n 1)" || {
  echo "arch-check: FAILED CLOSED, could not read arch-go's report (exit $?)" >&2
  exit 2
}
if [[ -z "${rules}" ]]; then
  echo "arch-check: FAILED CLOSED, no 'Total Rules' line in arch-go's output" >&2
  exit 2
fi
if [[ "${rules}" -eq 0 ]]; then
  echo "arch-check: FAILED CLOSED, arch-go ran 0 rules (is arch-go.yml in arch-go's schema?)" >&2
  exit 2
fi
if [[ "${rules}" -ne "${EXPECTED_RULES}" ]]; then
  echo "arch-check: FAILED CLOSED, arch-go ran ${rules} rules, expected ${EXPECTED_RULES} (a rule added or removed in arch-go.yml must change EXPECTED_RULES in scripts/arch-check.sh)" >&2
  exit 2
fi
# Each rule must match at least one package (#112). Colour codes are stripped
# first, in case arch-go colours its report.
empty="$(sed $'s/\x1b\\[[0-9;]*m//g' "${work}/arch-go.log" | awk '
  /^\[(PASS|FAIL)\] - / {
    if (n_rules > 0 && pkgs == 0) { print "PAT " pat; n_empty++ }
    n_rules++; pkgs = 0; pat = $0
    if (match($0, /pattern \047[^\047]*\047/)) pat = substr($0, RSTART + 8, RLENGTH - 8)
    next
  }
  /^\tPackage \047/ { pkgs++ }
  END {
    if (n_rules > 0 && pkgs == 0) { print "PAT " pat; n_empty++ }
    print "RULES " (n_rules + 0)
    print "EMPTY " (n_empty + 0)
  }')" || {
  echo "arch-check: FAILED CLOSED, could not read arch-go's report (exit $?)" >&2
  exit 2
}
# awk decides; bash only reads its lines, so no other tool can fail here. A
# missing or malformed RULES or EMPTY line is a refusal.
rule_lines="" n_empty="" pats=""
while IFS= read -r l; do
  case "${l}" in
    "RULES "*) rule_lines="${l#RULES }" ;;
    "EMPTY "*) n_empty="${l#EMPTY }" ;;
    "PAT "*) pats="${pats}${l#PAT }"$'\n' ;;
  esac
done <<<"${empty}"
if [[ ! "${n_empty}" =~ ^[0-9]+$ ]]; then
  echo "arch-check: FAILED CLOSED, could not count the rules matching no package in arch-go's report" >&2
  exit 2
fi
if [[ "${rule_lines}" != "${rules}" ]]; then
  echo "arch-check: FAILED CLOSED, ${rule_lines:-0} rule line(s) in arch-go's report, but Total Rules is ${rules} (has arch-go's report format changed?)" >&2
  exit 2
fi
if [[ "${n_empty}" -ne 0 ]]; then
  while IFS= read -r p; do
    [[ -n "${p}" ]] || continue
    echo "arch-check: FAILED CLOSED, the rule for ${p} matches no package (a misspelt pattern in arch-go.yml switches the rule off)" >&2
  done <<<"${pats}"
  exit 2
fi
case "${arch_rc}" in
  0) echo "arch-check: PASS (${rules} rules)" >&2; exit 0 ;;
  1) echo "arch-check: FAILED, a layer rule is broken (see above)" >&2; exit 1 ;;
  *) echo "arch-check: FAILED CLOSED, arch-go exited ${arch_rc}" >&2; exit 2 ;;
esac
