---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#140
created: 2026-12-11
---

# Work item 140: review against the ticket

**Spec source:** `docs/work/140/spec.md` (spec template v0.1), with `docs/work/140/context.md`. **Diff:** PR #146, `main...6ba7bcbbfa1cabdc676cc9690d45c52313e4583b` (base `f9e4198`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-11. It was given the spec, the context packet, the diff and the PR body. It also read the repo at the PR head (`6ba7bcb`) read-only, read the execute red and green logs in the work item, and used `gh` read-only (CI logs, link resolution, issue #140). **Attempt:** 1

**Verdict:** FAIL

The check is correct and fails closed. It regenerates at the `versions.env` pins with the same `go install` method the toolbox uses, so it is not exposed to a stale toolbox image. It exits 1 on today's drift and 0 after regeneration, and CI runs it inside the required `proto` job. The PR fails on one important finding: CONTRIBUTING.md, a document named in the definition of done, has two lists of what CI blocks, and neither names the new check (I1). Fixing it needs a commit. Every other finding is nice-to-have, and two of them (N2, N3) can be fixed in the PR body alone.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. The evidence records are in context E1-E5. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. All six rows are `cited`: the #140 intent and the 2026-12-11 run prompt, the `arch-check.sh` pattern (#87, #112), #113, CONTRIBUTING L65, `ci-passed.needs`, and #145/#142 for scope. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1-4 are pre-merge, item 5 is "none" with a reason, and row D names CONTRIBUTING.md and the Makefile help. |

**Grade:** usable with the gaps below.
- Context §6 names three documentation gaps: CONTRIBUTING L53, **README.md L109** and Makefile help L394. Row D carries only the first and the last, so README was dropped without a reason (N4).
- Solution 1 says "copy `proto/` and `api/`". The script copies only `proto/`. That is the safer choice: with `api/` copied in, a generator that wrote nothing would leave the committed spec in place to be compared with itself, and the check would pass. The spec text should follow the code.

## Diff stat

`git diff --stat f9e4198...6ba7bcb`: 7 files, +271 -7.

| Area | Files | Inside the predicted set? |
|---|---|---|
| CI | `.github/workflows/ci.yaml` (+7, one step in `proto`) | yes (Pn) |
| Make | `Makefile` (+15 -4: `.PHONY`, `openapi-check`, `openapi`, `script-test` list, help) | yes |
| Script | `scripts/openapi-check.sh` (new, 125) | yes |
| Script tests | `scripts/tests/openapi-check.test.sh` (new, 114); `scripts/tests/tmp.test.sh` (+1) | yes. The spec names the test (test plan row 1). The `tmp.test.sh` line is required by the repo's existing suite: it counts every script that sources `lib/tmp.sh` (commit `6ba7bcb` message: "failed with 22 targets for 23 files") |
| Generated spec | `api/v1/openapi.swagger.json` (+4 -2: the two tag descriptions only) | yes (matches E1/P1) |
| Docs | `CONTRIBUTING.md` (+6 -1) | yes |
| `internal/`, `cmd/`, `proto/`, `proto/buf.lock`, `docs/adr/` | none | yes (Pn, P3) |
| Work item | `docs/work/140/` | not in the diff yet. The review stage commits `review.md` |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `427e22c` (test only: `scripts/tests/openapi-check.test.sh`, 11:32:41) | `red-execute-1.log` L2-L40: `openapi-check.test: 2 passed, 17 failed`, exit 1. Each case gets 127 because the script does not exist yet. The two that pass are the vacuous "never runs dep update" and "never writes the committed spec". The real run on `main`'s spec, L42-L63: `scripts/openapi-check.sh` prints the two-tag-description diff and `FAILED, api/v1/openapi.swagger.json is out of date ...`, exit 1 (P1) | yes. `427e22c` is an ancestor of `4b41f2f` (11:38:58), the first implementation commit |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| The pins come from `versions.env` through `scripts/lib/versions.sh` | `openapi-check.sh` L51-L52 `version ... BUF_VERSION` / `PROTOC_GEN_OPENAPIV2_VERSION`, each `\|\| exit 2`. `versions.sh` accepts only `^[A-Za-z0-9._+-]+$`, so a pin value can't inject into the `bash -c` string at L79-L80 | holds |
| `golang:1.26-bookworm`, tree mounted read-only, temp dir from `lib/tmp.sh` at `/out` | L30, L72 `-v "${ROOT}:/repo:ro" -v "${work}:/out"`, L65 `tmp_dir work` (it exits 2 itself on failure) | holds |
| Inside: `go install` buf and `protoc-gen-openapiv2` at the pins; `buf generate --template buf.gen.openapi.yaml --path messaging/v1/chatmgmt.proto`; no `buf dep update` | L79-L82. `grep 'dep update' scripts/openapi-check.sh` matches only comments. The method is the same as `docker/toolbox.Dockerfile` L64-L69 (`go install ...@${BUF_VERSION}`, `...@${PROTOC_GEN_OPENAPIV2_VERSION}`), so the output is the same as a fresh toolbox's. The template uses `local: protoc-gen-openapiv2` (`proto/buf.gen.openapi.yaml`), so the installed plugin version is the one that runs | holds |
| Copy `proto/` and `api/` | L77 copies `proto/` only, and the spec is read from the generator's own output (L83). See step zero: safer than the spec | holds, with a safer deviation |
| Equal → 0 and `PASS`; different → `diff -u`, file named, how to fix, exit 1; container failed or no spec → 2 | L95-L101 (`cmp`, with 2+ refused), L117-L125 (`diff -u` with labels, `drc>1` refused, the message names the file and `make openapi`), L85-L93 (container rc ≠ 0 or `! -s` → 2) | holds |
| `--write` copies the generated spec over the committed one | L103-L114: `cp`, then `cmp` read-back, each refused with 2 on failure (K3) | holds |
| `make openapi-check` runs the script; `make openapi` runs it with `--write`; both in help | `Makefile` new targets after `proto`; help L403-L405 | holds |
| CI: the `proto` job gains `make openapi-check`; no new job; no branch-protection change | `ci.yaml` new step at the end of `proto`. `ci-passed.needs` unchanged | holds |
| The offline test, with stub `docker`, runs in `make script-test` | `Makefile` `script-test` last line. The CI [script-test job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48840192661/job/150177747577): `openapi-check.test: 19 passed, 0 failed`. This reviewer re-ran it at the head: 19/19 | holds |
| Regenerated spec = the two tag descriptions only | diff of `api/v1/openapi.swagger.json`: +4 -2, `description` on `AuthService` and `ChatMgmtService` | holds |
| ShellCheck clean | `docker run koalaman/shellcheck:stable -x scripts/openapi-check.sh scripts/tests/openapi-check.test.sh`, exit 0 (re-run by this reviewer) | holds |

PR-body claims (lens L2). All 15 distinct GitHub links resolve: the 6 blob paths exist at `6ba7bcb`, the 4 commits exist (`427e22c` touches only the test, `6ba7bcb` only `tmp.test.sh`), issues #140/#142/#145 are open, and comment 7628983536 is on #140.

| PR-body claim | Checked against | Result |
|---|---|---|
| "19 cases ... exit 2 on a failed container, no or an empty generated spec, a missing spec, template or pin, a failed write, and bad arguments" | test file: 19 PASS/FAIL lines; the cases match the list | holds |
| Red first, `427e22c` | commit, test only | holds (its failing output is not linked: N2) |
| Real run on `f9e4198`: exit 1, diff = two tag descriptions; after `make openapi`, exit 0, only the spec changed, `buf.lock` untouched (`4b41f2f`) | `4b41f2f` shows the spec diff and no `buf.lock` change. Neither the exit 1 nor the exit 0 can be seen at the link | partly (N2) |
| `tmp.test.sh` caught the missing target (`6ba7bcb`) | commit message | holds |
| CI green on this head, including the new step | [proto job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48840192549/job/150177749237) 17:49:23 `openapi-check: PASS (api/v1/openapi.swagger.json matches proto/)`; all 22 check runs succeeded (one superseded `assignee-check` run was cancelled; its rerun passed) | holds |
| Trade-off: slower on a cold cache | proto job: the step ran 17:47:51 → 17:49:23 (≈92 s, image pull and two `go install`s) | holds |
| "Left open: `make proto` still runs `buf dep update` (#145)" | #145 is "make deploy fails in a fresh worktree without generated proto code". It only warns that `make proto` rewrites `buf.lock`. It does not track changing `make proto` | does not hold as worded (N3) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | `make openapi-check` exits 1 on `main`'s spec and 0 after regeneration | `red-execute-1.log` L42-L63 (exit 1, two-description diff); `green-execute-1.log` L7-L10 (`make -s openapi-check`, PASS, exit 0) | yes |
| 2 | The `proto` job runs `make openapi-check` and passes on the PR head | [job 150177749237](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48840192549/job/150177749237), PASS line above | yes |
| 3 | `make script-test` includes and passes `openapi-check.test.sh` | [job 150177747577](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48840192661/job/150177747577): 19 passed, 0 failed | yes |
| 4 | The spec matches its sources at the pinned toolchain | as 2 | yes |
| D | Documents: CONTRIBUTING.md (generation section), Makefile help | **CONTRIBUTING.md** L53 and the new "The OpenAPI spec" section (L63-L65) match the code: committed, `make openapi`, no `buf dep update`, CI's `proto` job runs `make openapi-check`. The same file's two lists of what CI blocks, L32 and L541-L543, do not name the new check (I1). **Makefile help**: the `proto`, `openapi` and `openapi-check` lines and the `script-test` line match the targets | **partly** (I1) |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | shell, YAML, JSON and Markdown only |
| L2 A PR claim without a link to its source | yes (nice-to-have) | *How Tested* bullet 3: exit statuses not visible at `4b41f2f`, and no red output linked (N2). *Trade-offs* bullet 3: #145 cited for something it does not track (N3) |

Known failure classes (hooks-and-checks.md):

| Class | Hit? | Where |
|---|---|---|
| K1 fail closed | no | Missing pin, template or committed spec → 2. A failed container, or no or empty output → 2. `cmp` or `diff` errors → 2. Reviewer probe with a stub `docker` (scratch copy): an **unreadable** committed spec → `cmp exited 2` → exit 2, also with `--write`. An **empty** committed spec → exit 1 (drift, correct). These two cases have no fixture in the suite (N5) |
| K2 `MAKEFLAGS` | no | No script runs make. The new targets call the script directly, and CI calls `make openapi-check` with no inherited flags |
| K3 a failed step stops what follows | no | In the container, `set -uo pipefail` with `\|\| exit 3/4` on every step. On the host, `docker ... \|\| rc=$?` and then a refusal; `cp` then `cmp` read-back on `--write`. The failed-write case is tested (`chmod a-w`) |
| K4 check after the thing exists | no | `-s` and `cmp` run after the container has written `/out` |
| K5 `$()` passed to make | no | no values are passed to make |

Other gate checks:
- **Public artifacts:** `public-artifact-check.sh` on the PR body: `clean (1 input(s), 17 patterns)`, exit 0. On issue #140's body and its one comment (7628983536), fetched to scratch: `clean`, exit 0. The live PR body equals the input file byte for byte.
- **ADR amendments:** `adr-amendment-check.sh f9e4198 6ba7bcb`: `no ADR changed`, exit 0. The diff touches no ADR.
- **Real failure modes considered, no finding:**
  - *Same output as the committed toolchain*: same `go install` of the same module versions as the toolbox, and a local plugin.
  - *Network*: `go install` and the BSR deps need network. A failure exits 3 or 4 and the script exits 2, so CI goes red rather than passing.
  - *Cache volume*: Go and buf caches only. The output goes to a fresh `/out`, so a stale cache can't supply the spec.
  - *Linux root-owned output*: the file is created under a runner-owned 0700 directory. `rm -rf` and `cp` work, and `cp` keeps the destination's mode.
  - *macOS*: `tmp_dir` returns the resolved `/private/var/...` path, which Docker Desktop shares. The green log ran on macOS.
  - *Arguments*: exactly zero, or `--write`; anything else gives usage and exit 2.
  - *Pass without checking*: `api/` is not copied in, so the compared file can only come from the generator. A template whose `out` or `merge_file_name` changes makes the final `cp` fail, which exits 3 and refuses.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| I1 | important (row D: a named document not matching the code) | CONTRIBUTING.md has two lists of what CI blocks, and neither names the new OpenAPI check. **(a) L32** "What will CI block?" names proto breaking changes and the other blocking checks, but not a stale OpenAPI spec. **(b) L541-L543**, "Every PR triggers the CI pipeline ... All stages must pass before merge: 1. `buf lint` + `buf breaking`". That item describes the `proto` job, which now also runs `make openapi-check`. The repo keeps this list complete for each new check: `make lint-arch` (item 3, #87), `govulncheck` (17), `shared-scripts` (18). | head `CONTRIBUTING.md` L32, L541-L543; head `ci.yaml` `proto` job | Back to execute. Add the check to L32, and extend item 1, for example "`buf lint` + `buf breaking` + `make openapi-check` (the committed OpenAPI spec is what `proto/` generates)". |
| N1 | nice-to-have | `make ci-local` and `make ci-fast` don't run `openapi-check`, so a drifted spec passes them and fails CI. CONTRIBUTING L32 and README L107 say "if it passes locally, CI will pass". `lint-arch`, the check this one is modelled on, is in `ci-local`. Not blocking: the promise was already partial before this PR (`proto-breaking`, terraform, `script-test` and govulncheck are not in `ci-local`). | `Makefile` L129, L133 | Add `openapi-check` to `ci-local` (it needs Docker, as `lint-arch` does), in the same commit as I1 if convenient. |
| N2 | nice-to-have (L2) | *How Tested* bullet 3 links `4b41f2f` for "exit 1 ... after `make openapi`, exit 0". The commit shows the regenerated diff and that `buf.lock` is untouched, but neither exit status. Bullet 1 links the red commit `427e22c` but not its failing output. Under the agent-merge policy (`stages/review.md`), the PR body must link the red commit **and its failing output**, so this must be fixed before an agent merge. | PR body *How Tested*; the outputs exist only in the work item's local logs (`red-execute-1.log` L2-L40, L42-L63; `green-execute-1.log` L7-L10) | Fix in the PR body only. Quote the red suite summary (`2 passed, 17 failed`, exit 1: the script does not exist) and the real run's last line (`FAILED, api/v1/openapi.swagger.json is out of date ...`, exit 1), marked `(no link: a local run)`. Link the CI proto job for the exit 0 on the head. |
| N3 | nice-to-have (L2) | *Trade-offs* bullet 3 says "Left open: `make proto` still runs `buf dep update` (#145)". #145 is about `make deploy` without generated code. It only warns about `make proto`'s `dep update`, and no issue tracks changing `make proto`. The spec's Decision row says "#145's area", which is the same imprecision. | `gh issue view 145`: body L9-L10 | Fix in the PR body only: "(noted in #145, which does not change it)", or open an issue for `make proto` and link it. |
| N4 | nice-to-have | README.md still says `make proto` "generate[s] Go from proto definitions" (L109). It also writes the OpenAPI spec, and README does not mention `make openapi`. Context §6 named this gap; the spec's row D dropped it (step zero). | head `README.md` L109 | Update it with I1's commit: one line, or point at CONTRIBUTING's "The OpenAPI spec". |
| N5 | nice-to-have (K1 test row) | The suite has no fixture for an **unreadable** committed spec or an **empty** committed spec. The code handles both: exit 2 and exit 1, checked by this reviewer's probe. K1's test row asks for missing, unreadable, empty and unexpected input each. The suite also does not assert that the tree is mounted `:ro`, or that `api/` is not copied into the container. Those two properties are what keep the check from comparing the committed spec with itself. | `scripts/tests/openapi-check.test.sh` (no `chmod 000` or empty-committed case; no `:ro` assertion on `${T}/args`) | Add three cases: `chmod 000` spec → 2; empty spec → 1; `grep -F ':/repo:ro'` on the stub's args and no `cp -R /repo/api`. |

Every instance is listed. I1 names both CI lists in CONTRIBUTING.md, and those are the only two places that list the CI stages (`grep -n 'buf lint\|What will CI block' CONTRIBUTING.md`). N2 and N3 are the only PR-body claims that do not fully hold. N4 is the only other document from context §6 that is still stale.

**Fixable in the PR body only:** N2, N3. **Needs a commit:** I1 (blocking); N1, N4 and N5 can ride along.

## Raise the bar (not blocking)

- The OpenAPI `buf generate` command now exists twice: `Makefile` L88 (`make proto`, in the toolbox) and `openapi-check.sh` L82. If one changes and the other doesn't, `make proto` writes a spec the check rejects. Having `make proto` generate only the Go stubs and then call `scripts/openapi-check.sh --write` would leave one source.
- `make proto` still generates the spec with the toolbox image, which can be stale (context E3). Until the point above is done, it could print "commit the spec only from `make openapi`".
- `golang:1.26-bookworm` is a floating tag, hardcoded here as in `arch-check.sh`. Taking it from `versions.env`, or pinning it by digest, would put the last input of the generation under the pin rule.
- The BSR deps are fetched without authentication (the proto job's buf-action log: "No BSR credentials found"). A rate limit fails the step closed, not open, but turns CI red for a reason other than drift. The PR's rollback criterion would then call for a revert, so a retry or a token would be the better first response.
- The output path `/src/api/v1/openapi.swagger.json` is hardcoded and could be derived from the template's `out` and `merge_file_name`. Today a template change fails closed as "copy or install" (exit 3), with a misleading reason.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (I1 open)
- [ ] Every document in the definition of done updated and matching the code (CONTRIBUTING.md L32, L541-L543: I1)
- [ ] Head still green after this commit: n/a until `review.md` is committed. Current head `6ba7bcb` is green ([checks](https://github.com/ae-lexs/realtime-messaging-platform/commit/6ba7bcbbfa1cabdc676cc9690d45c52313e4583b/checks))

## Changelog

| Date | Change |
|---|---|
| 2026-12-11 | Review attempt 1 of PR #146 against #140. |
