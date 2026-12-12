---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#145
created: 2026-12-12
---

# Work item 145: review against the ticket

**Spec source:** `docs/work/145/spec.md` (spec template v0.1), with the context packet `docs/work/145/context.md`; issue #145 and its spec comment (issuecomment-7639300252); review attempt 1 (`docs/work/145/review.md`, FAIL on F1, F2; N1 nice-to-have). **Diff:** PR #148, `main...4093fa18307c7a53d93eacbfe410baefd5540123` (base `1353952`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-12, context given: spec, context packet, review attempt 1, diff, PR body, review stage contract, review lenses, known failure classes K1-K5, the repo at the head in detached scratch worktrees (read-only toward GitHub), CI, and the real toolbox. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes: all seven present |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: five rows, all `cited` |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: items 1-3 pre-merge, 4 test env, D names CONTRIBUTING.md |

**Grade:** usable as is. The gap attempt 1 noted (the "always regenerates, so a stale `gen/` is not deployed" promise in Proposed solution 2 was not delivered by the exit contract in solution 1) is now closed in the code (`buf generate --clean`, content hash). The spec's solution 1 text still reads `buf generate` and "tracked-file status is unchanged"; the code is stricter than that wording, not looser (N3).

## Diff stat

`git diff --stat 1353952 4093fa1`: 6 files, +330 / -2.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Deploy script | `scripts/deploy.sh` (+11) | yes |
| New script | `scripts/proto-gen.sh` (+61) | yes |
| Its test | `scripts/tests/proto-gen.test.sh` (+141) | yes |
| Make | `Makefile` (script-test list and help, +2/-1) | yes |
| Docs | `CONTRIBUTING.md` (+1/-1) | yes |
| Review artifact | `docs/work/145/review.md` (+114, attempt 1) | yes: the review stage's own artifact, not a finding |

Commits: `312de1a` (red 1), `331284b` (green 1), `37d6efc` (review 1), `e99a5ec` (red 2, test only: `git show --stat e99a5ec` lists only `scripts/tests/proto-gen.test.sh`), `4093fa1` (green 2). Nothing in `internal/`, `cmd/`, `proto/`, `api/`, `docker/` or `terraform/`. `adr-amendment-check.sh 1353952 4093fa1`: "no ADR changed between 1353952 and 4093fa1", exit 0.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `312de1a` (attempt 1, test only) | `docs/work/145/red-execute-1.log`: 2 passed, 10 failed; reproduced by review attempt 1 | yes (`312de1a` before `331284b`) |
| `e99a5ec` (attempt 2, test only) | `docs/work/145/red-execute-2.log`: 13 passed, 3 failed. Reproduced by this review: the suite at `e99a5ec` run against its own tree (a detached worktree of `e99a5ec`) gives `proto-gen.test: 13 passed, 3 failed`, rc 1, the same three FAILs as the log: "a stale stub from a removed proto is gone after the run" (rc 0, `OK (2 .pb.go ...)`), "the run writes nothing, an older gen/ exists: refused" (rc 0, `OK (1 ...)`), "the run changes an already-modified tracked file: refused" (rc 0, `OK (1 ...)`). The new K3 case passes at red, as expected: `deploy.sh` did not change between attempts in behaviour, only the test got stronger | yes (`e99a5ec` before `4093fa1`). One case was added in the green commit itself: `git diff e99a5ec 4093fa1 -- scripts/tests/` adds "a repo with no commit (git diff HEAD unreadable): refused", a refusal the fix introduced, with no red run (N1) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| F1 (attempt 1): a stub from a removed or renamed proto must not survive; "always regenerates, so a stale `gen/` is not deployed" | `scripts/proto-gen.sh` L46 runs `cd proto && buf generate --clean`; L9-L12 header; `scripts/deploy.sh` L28-L30 comment. `buf generate --help` in the pinned toolbox (buf 1.76.0, `versions.env` L11 `BUF_VERSION=v1.76.0`): "--clean  Prior to generation, delete the directories ... that the plugins will write to"; `proto/buf.gen.yaml` sends all three plugins to `../gen`. Real runs by this review (toolbox image with buf 1.76.0, fresh detached worktree of `4093fa1`): after adding `gen/messaging/v1/removed.pb.go` and a `common_old.pb.go` copy of `common.pb.go`, `go build ./gen/...` in the toolbox exits 1 (`common_old.pb.go:25:6: ChatType redeclared in this block`); `scripts/proto-gen.sh` then exits 0, `OK (7 .pb.go files ...)`, neither file remains, and `go build ./gen/...` exits 0. Also with the older local image (buf 1.75.0): a stray `gen/legacy/v0/x.pb.go` and `gen/events/stale.pb.go` are removed, and the file set after the run equals the fresh run's 14 files | holds |
| F1's K1 side: an older `gen/` must not stand in for a run that wrote nothing | `--clean` deletes `gen/` before generation, so the count at L55-L59 is this run's; test "the run writes nothing, an older gen/ exists: refused" | holds (mutation M2 below) |
| F2 (attempt 1): a second change to an already-modified tracked file is refused | `scripts/proto-gen.sh` L37-L43, L49-L53: the state is the `--untracked-files=no` status lines plus `git hash-object` of `git diff HEAD --binary --no-ext-diff --no-textconv`. Reproduced on the real tree by this review: in the worktree, `README.md` edited locally (` M README.md`), then `scripts/proto-gen.sh` with a `docker` wrapper on PATH that appends to `README.md` and then calls the real docker: exit 2, `proto-gen: FAILED CLOSED, buf generate changed tracked files`, with the two `content <hash>` lines differing. Same local edit, real run: `proto-gen: OK (7 ...)` (a dirty tree the run leaves alone still deploys) | holds |
| `git status` or `git diff` unreadable: refused | L39-L40 `|| return 1`, L43, L49; tests "not a git repo", "a repo with no commit (git diff HEAD unreadable)" | holds (mutation M4 below) |
| `buf generate` alone, default template, never `buf dep update` | L46; tests "runs buf generate in the toolbox", "never runs buf dep update", "default template only" | holds |
| Exit 0 `proto-gen: OK (<n> ...)` with a non-empty `*.pb.go`, nothing tracked changed | L55-L61. Real run in a fresh worktree (no `gen/` before): `proto-gen: OK (7 .pb.go files in gen/messaging/v1/)`, exit 0, 14 files, `git status --porcelain --ignored` shows only `!! gen/` | holds |
| `deploy.sh` step 0 before the IP lookup and terraform; stops on failure with the spec's message | `scripts/deploy.sh` L31-L35, ahead of `curl` (L38) and `tb terraform` (L44); test "deploy.sh stops when proto-gen.sh fails, before any cloud command" runs a copy with a failing `proto-gen.sh` stub and logging stubs for `curl`, `docker`, `terraform`, `gcloud`, `kubectl` | holds |
| N1 (attempt 1): the stop test is behavioural, not a grep | `scripts/tests/proto-gen.test.sh` L127-L138. Mutation M1 (`deploy.sh` L34 `exit 1` → `true`): `16 passed, 1 failed`, the failing case is this one | holds (fixed) |
| Added to `make script-test` | `Makefile` L221; CI `script-test` (run 48905749865) log: `proto-gen.test: 17 passed, 0 failed` | holds |
| CONTRIBUTING.md L69: deploy runs `buf generate --clean` alone before any cloud step, and stops if a tracked file's status or content would change, including one already modified | `CONTRIBUTING.md` L69 against `scripts/proto-gen.sh` L37-L53 and the F2 reproduction above | holds |

### Mutation tests (copies of `scripts/` in the scratch dir, suite run against each)

| # | Mutation | Result |
|---|---|---|
| M1 | `deploy.sh` L34 `exit 1` → `true` | 16/1: "deploy.sh stops when proto-gen.sh fails, before any cloud command" fails |
| M2 | drop `--clean` from `proto-gen.sh` L46 | 15/2: "a stale stub ... is gone" and "an older gen/ exists: refused" fail |
| M3 | `tracked_state` prints the status lines only (no content hash) | 16/1: "the run changes an already-modified tracked file: refused" fails |
| M4 | drop `|| return 1` after the `git diff | git hash-object` line | 16/1: "a repo with no commit (git diff HEAD unreadable): refused" fails |
| M5 | move the step-0 block after the `curl` line in `deploy.sh` | 15/2: the ordering case and the stop case fail |

Every mutation is caught.

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | `proto-gen.test.sh` fails first, then passes, in `make script-test` | red 1 (`312de1a`, 2/10) and red 2 (`e99a5ec`, 13/3, reproduced here); head 17/0 locally (`bash scripts/tests/proto-gen.test.sh`, rc 0) and in CI `script-test` | yes |
| 2 | A real `scripts/proto-gen.sh` run in a fresh worktree exits 0 and leaves no tracked change | `docs/work/145/green-execute-2.log`; reproduced here with the buf 1.76.0 toolbox (exit 0, 14 files, only `!! gen/`) | yes |
| 3 | `deploy.sh` runs `proto-gen.sh` before any cloud step and stops on its failure | `scripts/deploy.sh` L31-L35; the behavioural test and mutations M1, M5 | yes |
| D | Documents: CONTRIBUTING.md L69 | `CONTRIBUTING.md` L69 matches the code (`--clean`, status or content, already-modified files included) | yes |

Item 4 (dev window) is the verify stage's, not pre-merge.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go in the diff |
| L2 A PR claim without a link to its source | no | Links checked: head blobs of `scripts/proto-gen.sh`, `scripts/deploy.sh`, `scripts/tests/proto-gen.test.sh`, `Makefile`, `proto/buf.gen.yaml` resolve at `4093fa1`; `ci.yaml#L118-L119` at the head is `Generate proto stubs` / `cd proto && buf generate`; commits `312de1a…` and `e99a5ec815af…` and the attempt-1 review at `37d6efc…` exist (`git cat-file -t`: commit); issue #145 L5 holds the baseline ("attempt 1 failed this way; `buf generate`, then a re-run, deployed"); the spec comment holds the buf-alone, done-when and baseline claims; the checks page is green. `(no link)` claims checked: "`buf generate --help` from buf 1.76.0" is true (reproduced in the pinned image); "13 passed, 3 failed" true (reproduced); "17 cases" true; "the new case fails on that mutation" true (M1); the real-run results (fresh OK 7 files, `removed.pb.go` and `common_old.pb.go` gone, `go build ./gen/...` exit 0, dirty `README.md` OK) reproduced. Not reproduced: the "Delete a proto" `zz_extra.proto` run (the scratch deletion guard denied removing a file in the worktree; the stale-file runs above exercise the same `--clean` path) and "ShellCheck is clean" (no host shellcheck, the toolbox has none, and running the shellcheck image was denied); both are local-run claims carrying a true-in-kind `(no link: local runs)`. `public-artifact-check.sh` on the live PR body: "clean (1 input(s), 17 patterns)", exit 0 |

## Known failure classes

| Class | Hit? | Where |
|---|---|---|
| K1 Fail closed on missing, unreadable or unexpected input | no | every refusal has a case; the attempt-1 gap (an older `gen/` counted as this run's output) is closed by `--clean` (M2) |
| K2 `make` inherits `MAKEFLAGS` | no | no script runs make |
| K3 A failed step stops what follows | no | `deploy.sh` L32-L35 tests the status explicitly; the test now runs the stop with failing and logging stubs (M1) |
| K4 Check after the thing exists | no | the after-state and the stub count run after `buf generate` (L49, L55-L59) |
| K5 `$()` in values passed to make | no | none |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | One test case landed with the fix, not red first: "a repo with no commit (git diff HEAD unreadable): refused". It covers a refusal the fix itself introduced (`git diff HEAD` has no `HEAD` in an unborn repo), so there was no earlier code for it to fail against in the intended way; the PR body says only that `e99a5ec` "added four cases", which is true. Instance: `scripts/tests/proto-gen.test.sh` L91-L92 | `git diff e99a5ec 4093fa1 -- scripts/tests/` (2 added lines); M4 shows the case does test the new line | not blocking |
| N2 | nice-to-have | When only content changes (an already-modified file changed again), the refusal shows two `content <hash>` lines and no file name, so the operator has to find the file by hand. Instance: `scripts/proto-gen.sh` L50-L52 | the F2 reproduction above printed only `2c2 < content f65a17… > content 178852…`. A `git diff --stat HEAD` before and after, in the message, would name it | not blocking |
| N3 | nice-to-have | The spec's Proposed solution 1 still says `buf generate` and "the tracked-file status is unchanged"; the code is now `buf generate --clean` with status plus content. The code is stricter than the spec, not looser, and CONTRIBUTING.md and the PR body describe the code. Instance: `docs/work/145/spec.md` Proposed solution 1 (two bullets) | spec text vs `scripts/proto-gen.sh` L46, L37-L43 | not blocking |

No critical or important findings, so no SAFETY findings inside the `mistakes` class. Attempt 1's F1 and F2 are fixed (claims table, M2, M3, real-toolbox runs) and N1 is fixed (M1). Every instance of each kind is listed in its row.

## Raise the bar (not blocking)

- As attempt 1 noted, `deploy.sh` resolves `./scripts/proto-gen.sh` against the cwd. A run from a subdirectory would print "could not be produced" for what is really "not found". Outside #145's scope.
- Stale local toolbox images are real: this review's first runs used a 12-day-old local `wt-toolbox` image with buf 1.75.0 while `versions.env` pins 1.76.0. `--clean` behaved the same in both. This is context U2 and the PR body's Trade-offs bullet 4, already out of scope.

## Gate

- [ ] `review.md` committed on the PR head (the orchestrator commits this file)
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (CONTRIBUTING.md L69)
- [x] Public-artifact check passes on the PR body (`clean (1 input(s), 17 patterns)`)
- [x] ADR amendment check passes (`no ADR changed between 1353952 and 4093fa1`)
- [x] Head green before this commit: [checks on `4093fa1`](https://github.com/ae-lexs/realtime-messaging-platform/commit/4093fa18307c7a53d93eacbfe410baefd5540123/checks) (`gh pr checks 148`: all 22 pass)

**Verdict:** PASS (no critical or important findings; N1-N3 nice-to-have).

## Changelog

| Date | Change |
|---|---|
| 2026-12-12 | Review attempt 2 of PR #148 against #145: PASS. Attempt 1's F1 (`--clean`), F2 (content hash) and N1 (behavioural stop test) fixed and reproduced with the real toolbox and mutations M1-M5; three nice-to-haves (N1 a green-only test case, N2 the content refusal names no file, N3 the spec wording lags the code). |
