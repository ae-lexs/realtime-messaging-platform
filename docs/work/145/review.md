---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#145
created: 2026-12-11
---

# Work item 145: review against the ticket

**Spec source:** `docs/work/145/spec.md` (spec template v0.1), with the context packet `docs/work/145/context.md`; issue #145 and its spec comment. **Diff:** PR #148, `main...331284bbc00a147e021344b85c69ca1b6399b88a` (base `1353952`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-11, context given: spec, context packet, diff, PR body, review lenses, known failure classes K1-K5, the repo at the head (read-only) and CI. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes: all seven present |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: five rows, all `cited` (issue #145 intent, `ci.yaml` L118-L119, CONTRIBUTING.md L69, `deploy.sh` `tb`, #140) |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: items 1-3 pre-merge, 4 test env, D names CONTRIBUTING.md |

**Grade:** usable as is. One gap the spec leaves to the implementation: it promises "always regenerates, so a stale `gen/` from an older proto is not deployed either" (Proposed solution 2) but the exit contract (solution 1) only checks that a non-empty `*.pb.go` exists afterwards and that the tracked-file *status* is unchanged; neither check delivers that promise (F1, F2).

## Diff stat

`git diff --stat 1353952 331284b`: 5 files, +172 / -2.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Deploy script | `scripts/deploy.sh` (+10) | yes (Pn) |
| New script | `scripts/proto-gen.sh` (+50) | yes (Pn: a new script under `scripts/`) |
| Its test | `scripts/tests/proto-gen.test.sh` (+109) | yes (Pn) |
| Make | `Makefile` (script-test list and help, +2/-1) | yes (Pn) |
| Docs | `CONTRIBUTING.md` (+1/-1) | yes (Pn) |

Nothing in `internal/`, `cmd/`, `proto/`, `api/`, `docker/` or `terraform/`. `adr-amendment-check.sh 1353952 331284b`: "no ADR changed".

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `312de1a` (test only: `scripts/tests/proto-gen.test.sh`, +109) | `docs/work/145/red-execute-1.log`: `proto-gen.test: 2 passed, 10 failed`. Reproduced by this review: the suite from `312de1a` run against the `312de1a` tree gives the same 2/10 (the two passes are "never runs buf dep update" and "default template only", vacuous when nothing runs, as the PR body says) | yes: PR commits are `312de1a` then `331284b`; the test file is identical in both (`git diff 312de1a 331284b -- scripts/tests/` is empty) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| `proto-gen.sh` runs `docker compose run --rm -T toolbox sh -c "cd proto && buf generate"`, default template only, never `buf dep update` | `scripts/proto-gen.sh` L35; tests "runs buf generate in the toolbox", "never runs buf dep update", "default template only" | holds |
| It records `git status --porcelain --untracked-files=no` before and after, from the repo root | `scripts/proto-gen.sh` L27-L32, L38 (`cd "${ROOT}"` from `BASH_SOURCE`, so any cwd) | holds |
| Exit 0 and `proto-gen: OK (<n> ...)` when the run succeeded, a non-empty `*.pb.go` is in `gen/messaging/v1/`, and the status is unchanged | L44-L50; real run in a fresh detached worktree of `331284b` by this review: `proto-gen: OK (7 .pb.go files in gen/messaging/v1/)`, exit 0, 14 files, `git status --porcelain --ignored` shows only `!! gen/` | holds |
| Exit 2 `FAILED CLOSED, <reason>` on: toolbox run fails; no non-empty `*.pb.go`; tracked status changed; `git status` unreadable; an argument | L21-L25, L32, L36, L38-L42, L48; one test case each, all pass | holds (as worded; see F1, F2 for what the status and stub checks do not catch) |
| `deploy.sh` step 0, before the operator IP lookup and terraform, stops on non-zero with the spec's message | `scripts/deploy.sh` L26-L34, ahead of `curl` (L37) and the first `tb terraform` (L43). Behaviour reproduced by this review: a copy of `deploy.sh` with a `proto-gen.sh` stub exiting 2 and logging stubs for `curl`, `docker`, `terraform`, `gcloud`, `kubectl` printed the stop message, exited 1, and no stub was called | holds |
| "It always regenerates, so a stale `gen/` from an older proto is not deployed either" | `scripts/deploy.sh` L26-L29 comment; `buf generate` without `--clean` overwrites only the files the current protos produce | **does not hold** (F1) |
| Committed files must not change (Decision row 2; CONTRIBUTING: "stops the deploy if ... a tracked file would change") | `scripts/proto-gen.sh` L38-L42 compares status lines only | **does not hold for an already-modified tracked file** (F2) |
| Test: `deploy.sh` calls `proto-gen.sh` before its first `curl`, `terraform`, `docker build` | `scripts/tests/proto-gen.test.sh` L91-L104 (also `docker login`, `gcloud`) | holds |
| Added to `make script-test` | `Makefile` L221; CI `script-test` log: `proto-gen.test: 12 passed, 0 failed` | holds |
| CONTRIBUTING.md L69 says `make deploy` generates `gen/` itself, `buf generate` alone | `CONTRIBUTING.md` L69 | holds, except the "a tracked file would change" clause (F2) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | `proto-gen.test.sh` fails first, then passes, in `make script-test` | `docs/work/145/red-execute-1.log` (2/10), reproduced here; head: 12/0 locally and in CI `script-test` (run 48902649010) | yes |
| 2 | A real `scripts/proto-gen.sh` run in a fresh worktree exits 0 and leaves no tracked change | `docs/work/145/green-execute-1.log`; reproduced here (exit 0, 14 files, only `!! gen/`) | yes |
| 3 | `deploy.sh` runs `proto-gen.sh` before any cloud step and stops on its failure | `scripts/deploy.sh` L30-L34; stop reproduced with stubs (above) | yes |
| D | Documents: CONTRIBUTING.md L69 | `CONTRIBUTING.md` L69 says deploy generates `gen/` with `buf generate` alone before any cloud step. Its last clause ("it stops the deploy if ... a tracked file would change") overstates the check (F2) | partly (F2) |

Item 4 (dev window) is the verify stage's, not pre-merge.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go in the diff |
| L2 A PR claim without a link to its source | yes, one instance | PR body, Trade-offs bullet 2: "It always regenerates, so a stale `gen/` from an older proto is not deployed" carries `(no link: a design choice made at spec)` but is not true (F1). Every other claim links a source that holds it or carries a `(no link: reason)` that is true: the head blobs of `scripts/proto-gen.sh`, `scripts/deploy.sh`, `scripts/tests/proto-gen.test.sh` and `Makefile` resolve; `ci.yaml#L118-L119` at the head is `Generate proto stubs` / `cd proto && buf generate`; issue #145 holds the baseline (attempt 1 failed, re-run deployed) and the "first option" decision; the spec comment (issuecomment-7639300252) holds the buf-alone, done-when and measurement claims; commit `312de1a` resolves; the checks page is green. The live body equals the review input (only a trailing newline differs). `public-artifact-check.sh`: clean (17 patterns) |

## Known failure classes

| Class | Hit? | Where |
|---|---|---|
| K1 Fail closed on missing, unreadable or unexpected input | partly | Each listed refusal has a fixture and refuses. Not refused: a `gen/messaging/v1/*.pb.go` left from an earlier run is counted as this run's output, so a `buf generate` that exits 0 but writes nothing passes when an older `gen/` exists (reproduced with a stub; folded into F1, whose fix closes it) |
| K2 `make` inherits `MAKEFLAGS` | no | no script runs make; the Makefile change only adds a recipe line |
| K3 A failed step stops what follows | no in the code; test weaker than the row names | `deploy.sh` L31-L34 tests the status explicitly; `proto-gen.sh` runs without `set -e` and checks each step. The test for the stop is a grep, not the shim run K3 names (N1) |
| K4 Check after the thing exists | no | the stub count and the after-status run after `buf generate` (L38, L44-L48) |
| K5 `$()` in values passed to make | no | no values passed to make |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important (SAFETY: yes, deploy proceeds past step 0 with stale stubs) | "Always regenerates, so a stale `gen/` is not deployed" does not hold. `buf generate` runs without `--clean`, so it overwrites only the files today's protos produce; a `.pb.go` left from a proto since removed or renamed stays in `gen/`, the stub count includes it, and the run exits 0. Every image build then compiles it (`COPY . .`). A renamed proto leaves duplicate declarations, so the deploy stops at step 4 after terraform has applied, which is #145's own failure mode; a removed proto ships dead generated code. Also (K1, above): a run that writes nothing passes on an older `gen/`. Instances: `scripts/deploy.sh` L26-L29 comment; the PR body, Trade-offs bullet 2 (a false `(no link)` claim, L2); the spec's Proposed solution 2, which the code doesn't deliver | Reproduced in a fresh detached worktree of `331284b` with the real toolbox: (a) after a first run, adding `gen/messaging/v1/removed.pb.go` then `scripts/proto-gen.sh` gives `proto-gen: OK (8 .pb.go files ...)`, exit 0, and the file is still there; (b) a copy of `common.pb.go` as `common_old.pb.go` gives `proto-gen: OK (9 ...)`, exit 0, then `go build ./gen/messaging/...` in the toolbox exits 1: `ChatType redeclared in this block`. (c) stub `docker` that writes nothing, with an older `gen/messaging/v1/old.pb.go`: `proto-gen: OK (1 ...)`, exit 0. The toolbox's buf 1.76.0 has `buf generate --clean` ("Prior to generation, delete the directories ... that the plugins will write to"); `proto/buf.gen.yaml` writes all three plugins to `../gen` (both `gen/messaging` and `gen/events` come from it), so `--clean` drops only generated files. Fix: `buf generate --clean` in `proto-gen.sh` L35 (then the stub count proves this run's output), a stub case with a pre-existing stale file, and the test's argument check updated | back to execute |
| F2 | important (SAFETY: yes, a committed file changed and accepted) | The "no tracked file changed" check compares `git status --porcelain` lines, not content. When a tracked file is already modified (a dirty tree, which deploy allows), the generator can modify it again and the status line stays ` M <file>`, so the run exits 0. CONTRIBUTING.md L69 says the script "stops the deploy if ... a tracked file would change", which is then false. Instances: `scripts/proto-gen.sh` L31-L42; `CONTRIBUTING.md` L69 last clause; the script header ("no tracked file changed", L14) | Reproduced with a stub: a temp repo with a committed `README.md`, a local edit to it, and a stub `docker` that appends to it again: `proto-gen: OK (1 .pb.go files ...)`, exit 0, `git diff --stat` shows `README.md` with both edits. Fix: compare content as well as status, e.g. record `git diff HEAD --binary` (or a hash of it) with `--untracked-files=no` status before and after; add the dirty-then-modified case to the suite. Or, if the status check is the intended contract, narrow the CONTRIBUTING clause and the header to "a clean tracked file" | back to execute |
| N1 | nice-to-have | The test "deploy.sh stops when proto-gen.sh fails" is a grep for `./scripts/proto-gen.sh || {`; it passes when the block does not exit. K3 names a run with a shim that fails, asserting nothing after it ran | Mutation: a copy of the head scripts with `deploy.sh` L33 `exit 1` replaced by `true` still gives `proto-gen.test: 12 passed, 0 failed`. A behavioural case is cheap: a copy of `deploy.sh` in a temp git repo, a `proto-gen.sh` stub exiting 2, logging stubs for `curl`, `docker`, `terraform`, `gcloud`, `kubectl`; assert exit non-zero and an empty call log (this review ran exactly that, and the head passes it) | not blocking |

Every instance of each kind is listed in its row: F1 (deploy.sh comment, PR body Trade-offs bullet 2, spec promise, the stub count's K1 side), F2 (proto-gen.sh check and header, CONTRIBUTING.md L69).

## Raise the bar (not blocking)

- `deploy.sh` resolves `./scripts/proto-gen.sh` against the cwd, as it already does for `./scripts/auth-keys.sh`, `terraform/environments/dev` and the build context; `make deploy` always runs from the root, and from a non-repo cwd the script stops at `git rev-parse` before step 0. A run from another directory inside the repo would print "could not be produced" for what is really "not found". Resolving the repo root once at the top of `deploy.sh` would fix all of them; it is outside #145's scope.
- U1 (Linux root-owned `gen/`) does not bite this path: the toolbox rewrites as root, and the host only reads the files (`-s` and `docker build`). Worth a sentence in the script header if the deploy ever runs from Linux.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (F1, F2 open)
- [ ] Every document in the definition of done updated and matching the code (CONTRIBUTING.md L69 overstates, F2)
- [x] Head green before this commit: [checks on `331284b`](https://github.com/ae-lexs/realtime-messaging-platform/commit/331284bbc00a147e021344b85c69ca1b6399b88a/checks) (all success; one superseded `assignee-check` run cancelled, its rerun success)

**Verdict:** FAIL (F1, F2 important).

## Changelog

| Date | Change |
|---|---|
| 2026-12-11 | Review attempt 1 of PR #148 against #145. |
