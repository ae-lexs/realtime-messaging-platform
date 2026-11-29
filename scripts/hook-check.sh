#!/usr/bin/env bash
# shared-from: ae-lexs/ai-software-factory@bffe20089a14367f18a4d9487ae0ab5f84c00045 scripts/hook-check.sh
# Stale-hook check: warns when the hook git will run is not the repo's current
# one. The hook runs from the checked-out tree (core.hooksPath=.githooks), so a
# branch cut from an old main runs that old main's hook and scan script, with
# none of the fixes main has since gained.
# Came from a correction: in the pilot, branches cut before the gitleaks fix
# (https://github.com/ae-lexs/realtime-messaging-platform/pull/42) kept running the hook that scanned 0 bytes from a worktree.
#
# Usage: scripts/hook-check.sh [--strict] [MAIN_REF]
#   MAIN_REF  the current hook's source, default origin/main (as last fetched)
#   --strict  exit 1 on a warning (tests, CI); without it, always exit 0
#
# Warns when:
#   - the hooks are not enabled (core.hooksPath is not .githooks): run make hooks
#   - main changed the hook files after this branch forked from it, and this
#     branch did not change them: merge or rebase on main
#   - MAIN_REF does not exist, so the check can't run: git fetch
# The hook files are .githooks/ and scripts/gitleaks-scan.sh (the hook execs it).
# The pre-commit hook calls this first, so from this version on a stale branch
# warns at every commit. Branches older than this version can't; CI's gitleaks
# job is the backstop for them. Standard:
# https://github.com/ae-lexs/ai-software-factory/blob/main/standards/hooks-and-checks.md
set -uo pipefail

cd "$(git rev-parse --show-toplevel)" || exit 2

strict=0
if [[ "${1:-}" == --strict ]]; then strict=1; shift; fi
ref="${1:-origin/main}"
files=(.githooks scripts/gitleaks-scan.sh)
warned=0
warn() { echo "hook-check: WARNING. $*" >&2; warned=1; }

hooks_path="$(git config --get core.hooksPath || true)"
if [[ "${hooks_path}" != .githooks ]]; then
  warn "hooks are not enabled here (core.hooksPath='${hooks_path}'). Run: make hooks"
fi

if ! git rev-parse --verify --quiet "${ref}^{commit}" >/dev/null; then
  warn "${ref} not found, so the hook can't be compared with main's. Run: git fetch"
else
  base="$(git merge-base HEAD "${ref}" 2>/dev/null || true)"
  if [[ -z "${base}" ]]; then
    warn "HEAD and ${ref} share no history; the hook can't be compared"
  elif ! git diff --quiet "${base}" "${ref}" -- "${files[@]}"; then
    if git diff --quiet "${base}" HEAD -- "${files[@]}"; then
      warn "this branch runs an old hook: ${ref} changed $(git diff --name-only "${base}" "${ref}" -- "${files[@]}" | paste -sd, -) after the branch forked. Merge or rebase on ${ref#origin/}."
    else
      warn "this branch and ${ref} both changed the hook files since they forked; check which version runs"
    fi
  fi
fi

if [[ ${warned} -eq 0 ]]; then echo "hook-check: the hook matches ${ref}"; fi
[[ ${strict} -eq 1 && ${warned} -eq 1 ]] && exit 1
exit 0
