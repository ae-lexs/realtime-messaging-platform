#!/usr/bin/env bash
# Tests for scripts/proto-gen.sh (#145). Offline: a stub `docker` on PATH
# stands in for `docker compose run ... toolbox`. Run from the repo root, as the
# script runs it, it does what real `buf generate --clean` does when the args
# carry --clean (deletes gen/, the plugins' out directory, first), then writes
# what STUB_MODE says into gen/ (or a tracked file) and exits STUB_RC. Each case
# runs a copy of the script in its own temp git repo, so nothing touches this
# checkout. The last cases use the real scripts/deploy.sh: it must run
# proto-gen.sh before any cloud step, and a copy of it run with a failing
# proto-gen.sh stub must stop before any cloud command (K3).
# Usage: scripts/tests/proto-gen.test.sh (run by the repo's make target for script tests)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT
mkdir -p "${T}/bin" || exit 2

# STUB_MODE: ok (one non-empty .pb.go), none (writes nothing), empty (an empty
# .pb.go), tracked (ok, and also rewrites the tracked README.md).
cat >"${T}/bin/docker" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >"${STUB_ARGS}"
case "$*" in *"buf generate --clean"*) rm -rf gen || exit 97 ;; esac
case "${STUB_MODE:-ok}" in
  ok|tracked)
    mkdir -p gen/messaging/v1 && printf 'package messagingv1\n' >gen/messaging/v1/chatmgmt.pb.go || exit 98
    if [[ "${STUB_MODE}" == tracked ]]; then echo changed >>README.md; fi ;;
  empty) mkdir -p gen/messaging/v1 && : >gen/messaging/v1/chatmgmt.pb.go || exit 98 ;;
  none) ;;
esac
exit "${STUB_RC:-0}"
STUB
chmod +x "${T}/bin/docker"

# A fresh fake repo per case: the script, a committed README.md and proto/,
# and gen/ ignored, as in the real repo.
n=0
new_root() {
  n=$((n + 1))
  R="${T}/root${n}"
  mkdir -p "${R}/scripts" "${R}/proto" || exit 2
  cp "${HERE}/proto-gen.sh" "${R}/scripts/" 2>/dev/null || true
  printf 'readme\n' >"${R}/README.md"
  printf 'version: v2\n' >"${R}/proto/buf.gen.yaml"
  printf 'gen/\n' >"${R}/.gitignore"
  git -C "${R}" init -q && git -C "${R}" add -A &&
    git -C "${R}" -c user.name=test -c user.email=test@example.invalid commit -q -m init || exit 2
}

pass=0; fail=0
result() { # ok? name
  local s
  if [[ $1 -eq 1 ]]; then pass=$((pass + 1)); s=PASS; else fail=$((fail + 1)); s=FAIL; fi
  printf '%-4s %-64s\n' "${s}" "$2"
  [[ ${s} == PASS ]] || printf '       rc=%s out=[%s]\n' "${rc:-}" "$(tail -3 <<<"${out:-}")"
}
check() { # name want-rc want-text
  local ok=0
  [[ ${rc} -eq $2 ]] && grep -qF -- "$3" <<<"${out}" && ok=1
  result "${ok}" "$1"
}
run() { # mode rc [args...]
  local mode="$1" src="$2"; shift 2
  out="$(PATH="${T}/bin:${PATH}" STUB_ARGS="${T}/args" STUB_MODE="${mode}" STUB_RC="${src}" \
    bash "${R}/scripts/proto-gen.sh" "$@" 2>&1)"; rc=$?
}

new_root; : >"${T}/args"; run ok 0
check "stubs generated, nothing tracked changed: OK"               0 "proto-gen: OK"
ok=0; grep -qF 'compose run --rm -T toolbox' "${T}/args" && grep -qF 'cd proto && buf generate' "${T}/args" && ok=1
result "${ok}" "runs buf generate in the toolbox"
ok=0; grep -qF 'dep update' "${T}/args" || ok=1
result "${ok}" "never runs buf dep update"
ok=0; grep -qF -- '--template' "${T}/args" || ok=1
result "${ok}" "uses the default template only (Go stubs, not the spec)"

# K1: every state it can't vouch for is a refusal.
new_root; run ok 3
check "the toolbox run fails: refused"                             2 "FAILED CLOSED"
new_root; run none 0
check "the run writes no Go stubs: refused"                        2 "FAILED CLOSED, no generated Go"
new_root; run empty 0
check "the run writes only an empty .pb.go: refused"               2 "FAILED CLOSED, no generated Go"
new_root; run tracked 0
check "the run changes a tracked file: refused"                    2 "FAILED CLOSED, buf generate changed tracked files"
new_root; rm -rf "${R}/.git"; run ok 0
check "not a git repo (status unreadable): refused"                2 "FAILED CLOSED, could not read git status"
new_root; rm -rf "${R}/.git" && git -C "${R}" init -q || exit 2; run ok 0
check "a repo with no commit (git diff HEAD unreadable): refused"  2 "FAILED CLOSED, could not read git status or git diff"
new_root; run ok 0 --force
check "an argument: refused"                                       2 "usage"

# F1 (#145 review 1): a stub left from a proto since removed or renamed must not
# survive a run, and an older gen/ must not stand in for this run's output.
new_root; mkdir -p "${R}/gen/messaging/v1" && printf 'package messagingv1\n' >"${R}/gen/messaging/v1/removed.pb.go"
run ok 0
ok=0; [[ ${rc} -eq 0 && ! -e "${R}/gen/messaging/v1/removed.pb.go" ]] && ok=1
result "${ok}" "a stale stub from a removed proto is gone after the run"
new_root; mkdir -p "${R}/gen/messaging/v1" && printf 'package messagingv1\n' >"${R}/gen/messaging/v1/old.pb.go"
run none 0
check "the run writes nothing, an older gen/ exists: refused"      2 "FAILED CLOSED, no generated Go"

# F2 (#145 review 1): a tracked file already modified, then modified again by
# the run, is a tracked change too (its status line stays " M").
new_root; echo local-edit >>"${R}/README.md"; run tracked 0
check "the run changes an already-modified tracked file: refused"  2 "FAILED CLOSED, buf generate changed tracked files"
new_root; echo local-edit >>"${R}/README.md"; run ok 0
check "a dirty tree the run leaves alone: OK"                      0 "proto-gen: OK"

# deploy.sh: proto-gen.sh runs before the first cloud step, and its failure
# stops the deploy (an explicit status check, not set -e alone, K3).
D="${HERE}/deploy.sh"
first() { grep -n -E "$1" "${D}" | grep -v -E '^[0-9]+:[[:space:]]*#' | head -1 | cut -d: -f1; }
pg="$(first 'scripts/proto-gen\.sh')"
ok=0
if [[ -n "${pg}" ]]; then
  ok=1
  for pat in 'curl ' 'terraform ' 'docker build' 'docker login' 'gcloud '; do
    l="$(first "${pat}")"
    [[ -n "${l}" && ${pg} -lt ${l} ]] || ok=0
  done
fi
result "${ok}" "deploy.sh runs proto-gen.sh before curl, terraform, gcloud, docker"
# K3: run a copy of deploy.sh with a proto-gen.sh stub that fails and logging
# stubs for every cloud command; it must exit non-zero, say why, and call none.
new_root; cp "${D}" "${R}/scripts/deploy.sh" || exit 2
printf '#!/usr/bin/env bash\nexit 2\n' >"${R}/scripts/proto-gen.sh" && chmod +x "${R}/scripts/proto-gen.sh" || exit 2
mkdir -p "${T}/cloud" || exit 2
for c in curl docker terraform gcloud kubectl; do
  printf '#!/usr/bin/env bash\necho "%s $*" >>"%s/calls"\n' "${c}" "${T}" >"${T}/cloud/${c}" && chmod +x "${T}/cloud/${c}" || exit 2
done
: >"${T}/calls"
out="$(cd "${R}" && PATH="${T}/cloud:${PATH}" PROJECT_ID=p BILLING_ACCOUNT_ID=b bash scripts/deploy.sh 2>&1)"; rc=$?
ok=0; [[ ${rc} -ne 0 && ! -s "${T}/calls" ]] && grep -qF "deploy: stopped before any cloud step" <<<"${out}" && ok=1
result "${ok}" "deploy.sh stops when proto-gen.sh fails, before any cloud command"

echo "proto-gen.test: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
