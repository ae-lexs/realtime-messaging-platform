---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#140
created: 2026-12-11
---

# Work item 140: review against the ticket

**Spec source:** `docs/work/140/spec.md` (spec template v0.1), with `docs/work/140/context.md`. **Diff:** PR #146, `main...8a69bf7c7d9df1271c2351f3f31165fd910224ad` (base `f9e4198`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-11. It was given the spec, the context packet, the diff and the PR body. It also read the repo at the PR head (`8a69bf7`) read-only, read review attempt 1 (`docs/work/140/review.md` at `0c0bdb4`), ran the offline suite, ShellCheck and two real Docker runs of the check from scratch copies, and used `gh` read-only (check runs, job logs, link resolution, issue #140 and its spec comment, the `main` branch protection). **Attempt:** 2

**Verdict:** FAIL

The check itself is correct and fails closed. Attempt 1's blocking finding is fixed: both CI lists in CONTRIBUTING.md now name `make openapi-check` (`8a69bf7`), and N2-N5 from attempt 1 are fixed too. A real run on the head exits 0. The same script run against `main`'s spec exits 1 with the two-description diff. CI is green on `8a69bf7`, including the new step and the 24-case suite. The PR fails on one important finding, and the fix is in the PR body only, with no commit: five PR-body claims link a source that does not hold them (I1, lens L2). Three are in *Rollout and verification*, one is in *Trade-offs*, and one is in *How Tested*. One of them is also factually off: the body calls `CI Passed` "required", but branch protection on `main` does not list `CI Passed`. It lists the `proto` job itself, `Proto Lint & Breaking`, so the new step blocks a merge anyway. Attempt 1 checked the PR-body claims and missed these five instances. They are listed here, in one pass.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. The evidence records are context E1-E5. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. All six rows are `cited`. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1-4 are pre-merge, item 5 is "none" with a reason, and row D names CONTRIBUTING.md and the Makefile help. |

**Grade:** usable with the gaps below. None of them blocks this PR.
- Solution 1 still says "copy `proto/` and `api/`". The code copies only `proto/`, which is safer: the compared file can only come from the generator. Attempt 1 noted this, and the spec text was not updated.
- Context table row 7 and the Decision row say a step in the `proto` job is "covered by the existing required check", `CI Passed`. Branch protection on `main` does not list `CI Passed` as a required check. It lists `Proto Lint & Breaking` directly (`gh api repos/ae-lexs/realtime-messaging-platform/branches/main --jq .protection.required_status_checks.contexts`, enforcement `everyone`). The conclusion holds, because the step's own job is required, but the premise is wrong. The same wording is in the PR body (I1 d).
- Row D leaves out README.md (context §6 named it) and `docs/standards/GO.md`'s proto workflow (N2). README was updated anyway in `8a69bf7`.

## Diff stat

`git diff --stat f9e4198 8a69bf7`: 9 files, +444 -9.

| Area | Files | Inside the predicted set? |
|---|---|---|
| CI | `.github/workflows/ci.yaml` (+7, one step at the end of `proto`) | yes (Pn) |
| Make | `Makefile` (+15 -4: `.PHONY`, `openapi-check`, `openapi`, the `script-test` list, help) | yes |
| Script | `scripts/openapi-check.sh` (new, 125 lines) | yes |
| Script tests | `scripts/tests/openapi-check.test.sh` (new, 133 lines: 114 in `427e22c`, +19 in `3cf87bb`); `scripts/tests/tmp.test.sh` (+1) | yes. The test is named in the spec's test plan. `tmp.test.sh` must list every script that sources `lib/tmp.sh` (`6ba7bcb`) |
| Generated spec | `api/v1/openapi.swagger.json` (+4 -2: the two tag descriptions only) | yes (E1, P1) |
| Docs | `CONTRIBUTING.md` (+7 -3), `README.md` (+1) | CONTRIBUTING yes. README is not in Pn, but context §6 names it as a gap |
| Work item | `docs/work/140/review.md` (attempt 1, `0c0bdb4`) | yes (review stage) |
| `internal/`, `cmd/`, `proto/`, `proto/buf.lock`, `docs/adr/` | none | yes (Pn, P3) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `427e22c` (test only, `scripts/tests/openapi-check.test.sh`, 11:32:41) | Recorded in `docs/work/140/review.md` at `0c0bdb4`, red-first row: the suite gave `2 passed, 17 failed` and exit 1, because the script did not exist. The real run on `main`'s spec exited 1. This reviewer reproduced the real red: the head's `scripts/openapi-check.sh`, run in a scratch copy of the head tree with `api/v1/openapi.swagger.json` taken from `f9e4198`, printed the diff (`+ "description"` on `AuthService` and `ChatMgmtService`, nothing else) and `openapi-check: FAILED, api/v1/openapi.swagger.json is out of date with proto/ at the versions.env pins; run make openapi and commit it`, exit 1 | yes. `git merge-base --is-ancestor 427e22c 4b41f2f` holds, and `4b41f2f` (11:38:58) is the first implementation commit |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| Pins come from `versions.env` through `scripts/lib/versions.sh` | `scripts/openapi-check.sh` `version ... BUF_VERSION` and `version ... PROTOC_GEN_OPENAPIV2_VERSION`, each `\|\| exit 2`. `versions.sh` accepts only `^[A-Za-z0-9._+-]+$`, so a pin can't inject into the `bash -c` string, and a missing or unreadable file returns 2. Reviewer probe: `chmod 000 versions.env` gave `versions: FAILED CLOSED`, exit 2 | holds |
| `golang:1.26-bookworm`, tree mounted read-only, temp dir from `lib/tmp.sh` at `/out` | `GO_IMAGE`, `-v "${ROOT}:/repo:ro" -v "${work}:/out"`, `tmp_dir work` | holds |
| Install buf and `protoc-gen-openapiv2` at the pins, then `buf generate --template buf.gen.openapi.yaml --path messaging/v1/chatmgmt.proto`, with no `buf dep update` | the `bash -c` body. Every step is `\|\| exit 3/4`. `dep update` appears only in comments. `proto/buf.gen.openapi.yaml` uses `local: protoc-gen-openapiv2`, so the installed plugin is the one that runs | holds |
| Copy `proto/` and `api/` | only `proto/` is copied. The output is read from the generator's own `/src/api/v1/openapi.swagger.json` | holds, and the deviation is safer (step zero) |
| Equal → 0 and `PASS`; different → `diff -u`, file named, how to fix, exit 1; container failed or no spec → 2 | `cmp -s` with 2+ refused; `diff -u` with labels and `drc>1` refused; container rc ≠ 0 → 2; `! -s` generated → 2 | holds |
| `--write` copies the generated spec over the committed one | `cp`, then a `cmp` read-back, each refused with 2 on failure | holds |
| `make openapi-check` and `make openapi`; both in help | `Makefile` targets after `proto`; help lines under "Proto:" | holds |
| CI: a `make openapi-check` step in the `proto` job; no new job; no branch-protection change | `ci.yaml` step "OpenAPI spec is up to date (make openapi-check)". Job log [150350691355](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48889112452/job/150350691355): `openapi-check: buf v1.76.0, protoc-gen-openapiv2 v2.30.0 in golang:1.26-bookworm`, then `openapi-check: PASS (api/v1/openapi.swagger.json matches proto/)`. `Proto Lint & Breaking` is a required check on `main` | holds |
| Offline test with a stub `docker`, in `make script-test` | `Makefile` `script-test`, last line. CI [script-test job 150350689822](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48889112394/job/150350689822): `openapi-check.test: 24 passed, 0 failed`. Re-run by this reviewer at the head: 24 passed, 0 failed | holds |
| Regenerated spec = the two tag descriptions only | `api/v1/openapi.swagger.json` +4 -2. Real run on the head by this reviewer: `PASS`, exit 0, and the checkout was left clean (`git status --short` empty) | holds |
| ShellCheck clean | `koalaman/shellcheck:stable -x scripts/openapi-check.sh scripts/tests/openapi-check.test.sh scripts/tests/tmp.test.sh`, exit 0 | holds |
| Attempt 2 fixes (attempt 1 I1, N2-N5) | I1: `CONTRIBUTING.md` L32 and L543 name `make openapi-check`. N4: `README.md` L110. N5: `3cf87bb` adds cases for an unreadable spec (2, also with `--write`), an empty spec (1), the `:ro` mount and no `/repo/api`. A reviewer mutant (rw mount plus `cp -R /repo/api`) fails exactly those two new cases. N2, N3: PR body. N1 (`ci-local`) was not taken up (carried over as N1 below) | holds |

PR-body claims (lens L2). Every link resolves. That is 18 distinct GitHub URLs: the 6 blob paths exist at `8a69bf7`, and `docs/work/140/review.md` exists at `0c0bdb4`. The 6 commits exist. Issues #140 and #142 are open. Comment 7628983536 is on #140. Job 150177749237 is `Proto Lint & Breaking`, success, on `6ba7bcb`. The live PR body is byte-identical to the reviewed input.

| PR-body claim | Checked against | Result |
|---|---|---|
| What: the script, the make targets, the CI step | the three blob links at `8a69bf7` | holds |
| Why 1: the spec had drifted, two descriptions missing, and nothing checked it (#140) | issue #140, Problem | holds |
| Why 2: a stale toolbox generates yet another spec (spec comment) | comment 7628983536, "Evidence" bullet | holds |
| How Tested 1: red first in `427e22c`; its output and the exit 1 on `main` are recorded in the review at `0c0bdb4` | `427e22c` touches only the test. Review attempt 1, red-first row: "2 passed, 17 failed", exit 1 | holds |
| How Tested 2: 24 cases, listed | `scripts/tests/openapi-check.test.sh`: 24 result lines, and the listed cases are there, **except** "unreadable ... template or pin": there is no case for an unreadable template or an unreadable `versions.env` | does not hold in full (I1 e) |
| How Tested 3: exit 1 on `f9e4198`; after `make openapi` only the spec changed and `buf.lock` was untouched (`4b41f2f`); CI then passes (job 150177749237) | `4b41f2f` diff; the job log's `PASS` line on `6ba7bcb` | holds |
| How Tested 4: `tmp.test.sh` caught the missing target (`6ba7bcb`) | commit message | holds |
| How Tested 5: CONTRIBUTING's two lists and README name the check (`8a69bf7`) | `8a69bf7` diff | holds |
| How Tested 6: CI on this head, including the new step | 24 check runs on `8a69bf7`: 22 success, plus 2 cancelled superseded runs (`pr-title-check`, `pr-body-check`) whose re-runs succeeded | holds |
| Trade-offs 1: installs per run, slower on a cold cache, immune to a stale image | `arch-check.sh` pattern; spec comment "Evidence"; step duration 22:27:26 → 22:29:04 (≈98 s) | holds |
| Trade-offs 2: "already behind the required `CI Passed`, so branch protection is unchanged" (link: `ci.yaml`) | `ci.yaml` shows `ci-passed.needs` includes `proto`, but cannot show what is required. Branch protection on `main` does not list `CI Passed`. It lists `Proto Lint & Breaking` itself | conclusion holds, stated reason wrong, link does not hold it (I1 d) |
| Trade-offs 3: left open `make proto`'s `dep update` "(no link: ...)"; #142 | a `(no link: reason)` escape; #142 is the error-schema issue | holds |
| Rollout 1: definition of done (spec comment) | comment, "Done when" | holds |
| Rollout 2: "Measurement plan: none, a CI check with no runtime behaviour" (spec comment) | the comment has Change, Evidence, Decisions and Done when, and no measurement plan | link does not hold it (I1 a) |
| Rollout 3: "Flag: none; a CI check is on or off with its step" (#140) | #140's body has no flag statement | link does not hold it (I1 b) |
| Rollout 4: "Rollback criteria: revert this PR if the step fails on `main` for a reason other than drift" (#140) | #140's body and comment have no rollback criterion | link does not hold it (I1 c) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | `make openapi-check` exits 1 on `main`'s spec and 0 after regeneration | Red-first row: reviewer real run, exit 1 on the `f9e4198` spec; reviewer real run on the head, exit 0. The work item's red and green logs are summarised in review attempt 1 | yes |
| 2 | The `proto` job runs `make openapi-check` and passes on the PR head | [job 150350691355](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48889112452/job/150350691355), `PASS` line | yes |
| 3 | `make script-test` includes and passes `openapi-check.test.sh` | [job 150350689822](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48889112394/job/150350689822): 24 passed, 0 failed | yes |
| 4 | The spec matches its sources at the pinned toolchain | as 2, and the reviewer's real run | yes |
| D | Documents: CONTRIBUTING.md (generation section), Makefile help | **CONTRIBUTING.md**: L53 (`make proto` writes the Go stubs and the spec), L63-L65 "The OpenAPI spec" (committed; `make openapi`; no `buf dep update`; CI's `proto` job runs `make openapi-check`), L32 and L543 (CI lists). All of them match the code. **Makefile help**: the `proto`, `openapi`, `openapi-check` and `script-test` lines match the targets. (README L110 was also updated and matches.) | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | shell, YAML, JSON and Markdown only |
| L2 A PR claim without a link to its source | yes (important, I1) | PR body *Rollout and verification* bullets 2, 3 and 4; *Trade-offs* bullet 2; *How Tested* bullet 2 ("unreadable ... template or pin") |

Known failure classes (`standards/hooks-and-checks.md`):

| Class | Hit? | Where |
|---|---|---|
| K1 fail closed | no | A missing pin, template or committed spec gives 2. An unreadable pin gives 2 (`versions.sh`, reviewer probe). An unreadable committed spec gives 2 (`cmp` exits 2; tested). An empty committed spec counts as drift, exit 1 (tested). A failed container gives 2, and so does a missing or empty generated spec. `cmp` and `diff` errors give 2. An unreadable template on the host is not refused, but the template is read only inside the container: the container either reads it or fails at `cp`/`buf generate`, which gives 2. So nothing passes unchecked. No test covers this (I1 e is about the wording only) |
| K2 `MAKEFLAGS` | no | No script runs make. The new targets call the script directly |
| K3 a failed step stops what follows | no | In the container, `set -uo pipefail` and `\|\| exit 3/4` on every step. On the host, `docker ... \|\| rc=$?` is refused, and `--write` does `cp` and then a `cmp` read-back. The failed-write case is tested (`chmod a-w`) |
| K4 check after the thing exists | no | `-s` and `cmp` run after the container has written `/out` |
| K5 `$()` passed to make | no | no values are passed to make |

Other gate checks:
- **Public artifacts:** `public-artifact-check.sh` on the PR body: `clean (1 input(s), 17 patterns)`, exit 0.
- **ADR amendments:** `adr-amendment-check.sh f9e4198 8a69bf7`: `no ADR changed between f9e4198 and 8a69bf7`, exit 0.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| I1 | important (lens L2). Safety: **no**. The check, its inputs and its exit contract are unaffected, and the one factual error (d) concerns a reason, not the outcome | Five PR-body claims link a source that does not hold them. **(a)** *Rollout* "Measurement plan: none, a CI check with no runtime behaviour" links the #140 spec comment, which has no measurement plan. **(b)** *Rollout* "Flag: none ..." links #140, which says nothing about a flag. **(c)** *Rollout* "Rollback criteria: revert this PR if the step fails on `main` for a reason other than drift" links #140, which has no rollback criterion. This one is a decision made in the PR body itself. **(d)** *Trade-offs* bullet 2 says the step is "already behind the required `CI Passed`" and links `ci.yaml`. `ci.yaml` can't show what is required, and in fact `CI Passed` is **not** a required check on `main`. The required check is `Proto Lint & Breaking`, the `proto` job itself, so the conclusion ("branch protection is unchanged", the step blocks a merge) holds for a different reason. **(e)** *How Tested* bullet 2 lists "exit 2 on ... a missing or unreadable spec, template or pin" as covered by the 24 cases and links the suite. The suite has no case for an unreadable template or an unreadable pin. (The code handles both: probes under K1.) | Reproduction: `gh issue view 140 -R ae-lexs/realtime-messaging-platform` and `gh api repos/ae-lexs/realtime-messaging-platform/issues/comments/7628983536 --jq .body` (no measurement plan, flag or rollback text); `gh api repos/ae-lexs/realtime-messaging-platform/branches/main --jq .protection.required_status_checks.contexts` (lists `Proto Lint & Breaking`, not `CI Passed`); `grep -n 'chmod' scripts/tests/openapi-check.test.sh` (only the spec and `api/v1` are made unreadable or read-only) | Fix in the PR body only, with no commit. (a)-(c): mark each `(no link: decided in this PR; a CI check has no runtime behaviour, flag or rollout state)`, or link `docs/work/140/spec.md` once it is in the repo. (d): "the step runs in the `proto` job, `Proto Lint & Breaking`, which is a required check on `main`, so branch protection is unchanged" (no link: branch protection settings), or link `ci.yaml` only for the job. (e): "a missing or unreadable spec, a missing template or pin". Attempt 1 rated two L2 hits of this kind (its N2, N3) as nice-to-have. L2's own severity is important, so this attempt follows the lens |
| N1 | nice-to-have (carried over from attempt 1 N1, not taken up) | `make ci-local` and `make ci-fast` don't run `openapi-check`, so a drifted spec passes them and fails CI. CONTRIBUTING L32 still says "if it passes locally, CI will pass". The check it is modelled on, `lint-arch`, is in both | `Makefile` L129, L133 | Add `openapi-check` to `ci-local` |
| N2 | nice-to-have | `docs/standards/GO.md` "Proto-First Development" (L337-L346) is the workflow for changing a proto: "Run `make proto` ... Commit everything except `gen/`". It doesn't mention `make openapi`. Followed as written, it commits a spec generated by the local toolbox image, which can be stale (context E3) and fail the new check, and it commits the `buf.lock` rewrite. Not in row D, and context §6 did not find it | head `docs/standards/GO.md` L337-L346 | Add a step: "after a proto change, run `make openapi` and commit `api/v1/openapi.swagger.json`" |
| N3 | nice-to-have | The "never copies api/ in" case greps for the literal `/repo/api`. A mutant that copies the whole tree (`cp -R /repo/. /src`), which brings the committed spec in, passes all 24 cases. It would fail open only if `buf generate` then succeeded without writing the spec, so today's code is fine. The test is weaker than the PR body's "so the compared spec can only come from the generator" | reviewer mutant in scratch: `sed 's#cp -R /repo/proto /src/proto#cp -R /repo/. /src#'`, suite `24 passed, 0 failed` | Assert positively that the copy step is exactly `cp -R /repo/proto /src/proto`, or have the stub fail any container whose script copies anything other than `/repo/proto` |

Every instance is listed. I1 lists all five PR-body claims whose link does not hold them. The other eleven claim rows above hold. N2 is the only document outside row D found still describing the old proto workflow: `grep -rn 'make proto' --include=*.md`, excluding `docs/work/` and `docs/adr/`, matches README L109, CONTRIBUTING L53 and L69 (both already accurate) and GO.md L342.

**Fixable in the PR body only:** I1 (blocking). **Needs a commit:** none blocking; N1, N2 and N3 are optional.

## Re-check of the PR body (I1)

I1 needed no commit, so it was fixed in the PR body in the same session (`stages/execute.md` rule 7, exception): (a)-(c) are marked `(no link: ...)`, (d) now names `Proto Lint & Breaking` as the required check (no link: branch protection settings), and (e) lists only the unreadable cases the suite has. A fresh-context re-check, given the spec, the diff and the live PR body, checked every claim against the code, the links and the GitHub API: **PASS**. All 18 links resolve; `Proto Lint & Breaking` is in `main`'s required status checks; the suite has 24 cases and passes on a clean export of `8a69bf7`; `public-artifact-check` clean. Two nits it raised (link the Makefile `proto` target; `4b41f2f` alone can't show "only the spec changed", the review.md link carries the run records) are nice-to-have.

**Verdict after the re-check:** PASS. I1 is closed; N1-N3 are nice-to-have and stay out (follow-up rule: nice-to-haves never become issues). No finding is critical or in-class safety, so the landing condition holds.

## Raise the bar (not blocking)

- The OpenAPI `buf generate` command exists twice: in `Makefile` `proto` and in `scripts/openapi-check.sh`. If `make proto` generated only the Go stubs and then called `scripts/openapi-check.sh --write`, there would be one source, and the stale-toolbox path (E3) would be gone.
- `golang:1.26-bookworm` is a floating tag. Pinning it in `versions.env`, or by digest, would bring the last input of the generation under the pin rule.
- The spec's premise that `CI Passed` is the required check (step zero) also appears in the issue's Decision table. Correcting it there would keep future specs from inheriting it.

## Gate

- [x] `review.md` committed on the PR head
- [x] No open critical or important findings (I1 fixed in the PR body; re-check PASS)
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: n/a until `review.md` is committed. Current head `8a69bf7` is green ([checks](https://github.com/ae-lexs/realtime-messaging-platform/commit/8a69bf7c7d9df1271c2351f3f31165fd910224ad/checks))

## Changelog

| Date | Change |
|---|---|
| 2026-12-11 | Review attempt 2 of PR #146 against #140. |
| 2026-12-11 | Re-check of the PR body after the I1 fix: PASS. |
