---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#89
created: 2026-12-06
---

# Work item #89: review against the ticket

**Spec source:** issue #89, spec `docs/work/89/spec.md` (spec template v0.1), amended by the owner's D2 decision after review attempt 1 (only a backticked CI job or make target counts) and the two follow-on decisions in https://github.com/ae-lexs/realtime-messaging-platform/issues/89#issuecomment-7452150477. **Diff:** PR #117, `main...5240369` (`e398bb9...5240369`; red 1 `f72f691`, green 1 `1c0e829`, docs `10276ac`, red 2 `03c5b99`, green 2 `5240369`).
**Reviewer:** fresh-context reviewer (Claude), 2026-12-06, context given: spec, the owner's D2 amendment and the two follow-on decisions, review attempt 1 (`docs/work/89/review.md`, findings F1-F3 and N1-N4), PR body, diff, review template, lenses, known failure classes, public-artifact standard, and a read-only checkout at `5240369`. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes: all seven, plus rollback criteria and changelog |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: D1-D7 cited to issuecomment-7450327543; D2 is amended by the owner after review attempt 1, with follow-ons (a) and (b) in issuecomment-7452150477 |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: items 1, 2, D pre-merge, 3 after merge (admin); Documents row names CONTRIBUTING.md, GO.md, TERRAFORM.md |

**Grade:** usable with one gap. The spec text still describes the superseded D2 (c): Proposed solution 1 says what runs is derived from `.golangci.yml`, `terraform/.tflint.hcl` and workflow scripts, and the D2 row says "(c) derived from config, plus a short reviewed list". The amendment lives only on the issue (N5).

## Diff stat

`git diff --stat e398bb9...5240369`: 46 files, +699 / -35.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Docs | `CONTRIBUTING.md`, `docs/standards/GO.md`, `docs/standards/TERRAFORM.md` | yes |
| CI | `.github/workflows/claims-check.yaml` (own workflow, D1 (a)) | yes |
| Make | `Makefile` (target, `.PHONY`, `ci-local`, `ci-fast`, `script-test`, `help`) | yes |
| Check | `scripts/claims-check.sh`, `scripts/claims_check.py`, `scripts/tests/claims-check.test.sh`, 37 fixture files under `scripts/tests/fixtures/claims-check/` | yes; the `.golangci.yml` and `.tflint.hcl` fixtures from attempt 1 are gone, per follow-on (b) |
| Docker files | none | yes: pinning moved to #113 (D7 (b)) |

Nothing in `internal/`, `cmd/`, `terraform/`.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `f72f691` (red 1) | CI run https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47605253958: 7 of 28 claims failing on the unfixed docs (reproduced in attempt 1) | yes: doc fixes are `1c0e829`, `10276ac` |
| `03c5b99` (red 2) | Reproduced here: the test suite at `03c5b99` against the script at `03c5b99`: `claims-check: 2 passed, 18 failed`. All 18 failures are exit 2 `FAILED CLOSED. can't read /repo/.golangci.yml`, because the new fixtures no longer carry the config the old check required. To see the red for the right reason, the `bare` fixture was run against the old script with the old `.golangci.yml` and `.tflint.hcl` fixtures added: `12 claim(s), 2 failing`, so the old logic accepts six of the eight bare lines (linter, backticked script, `go test -tags=integration`, unbackticked job name, unbackticked `make lint`, `go test -race ./...`) that the new rule must fail. The red holds in substance; the PR body's description of it is loose (N1) | yes: the rule change is `5240369` |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| D3: a claim is a line with "enforced", "CI-enforced", "checked" or "blocking", case-insensitive, whole words | `scripts/claims_check.py` `CLAIM` | holds |
| D3: Review-enforced and marker exemptions; fenced code skipped | `main()`; fixture `exempt` | holds (a line holding "review-enforced" anywhere is exempt as a whole: N4) |
| D2 as amended: a claim counts only with a backticked CI job or make target; a bare tool or command never counts | `check_line`: a span's whole text (whitespace-folded, lower-cased) must equal a job id or job name, or be `make <target>` | holds, with an edge: a backticked command whose text equals a job name counts (`terraform validate` = job "Terraform Validate", case-insensitive), and job ids that are common words (`test`, `build`) count (N2) |
| Follow-on (a): only a Makefile target a workflow's `run:` line calls directly counts | `workflow_names` + `make_calls`; fixture `bare` lines 11-12 | holds; a `workflow_dispatch`-only or `if: false` job still counts (N3) |
| Follow-on (b): reads the Makefile and the workflows, not `.golangci.yml` or `.tflint.hcl` | `makefile_targets`, `workflow_names`; no other config read | holds |
| A claim naming a tool that doesn't run fails (go-arch-lint) | `NOT_RUN`; fixture `not-run` | holds |
| K1: fails closed on missing, unreadable or unexpected config | `Refusal` paths; fixtures missing, unreadable (a folder named `Makefile`), target-less `Makefile`, no workflow, missing `docs/standards` | holds for every case CONTRIBUTING lists; an empty workflow file, an empty `CONTRIBUTING.md` and an empty `docs/standards/` are accepted (safe direction, N6) |
| Exit codes 0/1/2; container failure is a refusal | `scripts/claims-check.sh` (rc > 2 becomes 2) | holds |
| `make claims-check` in `ci-local`, `ci-fast`, `script-test`, own CI job | `Makefile`; `.github/workflows/claims-check.yaml` runs the fixtures and `make claims-check` on every PR and push to `main` | holds |
| Green: 24 claims, 0 failing; fixtures 20/0 | run here at `5240369`: `scripts/claims-check.sh` → `claims-check: 24 claim(s), 0 failing`, exit 0; `/bin/bash scripts/tests/claims-check.test.sh` → `20 passed, 0 failed`; PR check runs all green on `5240369`, `claims-check` SUCCESS | holds |

### Attempt 1 findings

| Finding | Fixed? | Evidence |
|---|---|---|
| F1: docs said `make test-integration` needs `make up`; no `up` target | yes | `CONTRIBUTING.md:543` and `docs/standards/GO.md:473` now say `make dev`, which is `docker compose up --build` (`Makefile:18-19`); no `make up` left in either doc |
| F2: a backticked command that never runs (`go test -tags=integration`) passed | yes | fixture `bare` line 9 fails (`names no CI job or make target in backticks`); planted lines P02 and P09 below fail |
| F3: unbackticked job names matched | yes | fixture `bare` line 10 fails; planted P03 (bare "Unit Tests job") and P06 (job name inside a longer span, `` `Go Lint job` ``) fail; the CONTRIBUTING "Enforcement claims" text now matches the code |

### Adversarial runs

Head script on a scratch copy of the head's `CONTRIBUTING.md`, `docs/standards/`, `Makefile` and `.github/workflows/`, with lines appended to `CONTRIBUTING.md`: `49 claim(s), 12 failing`, exit 1.

| Planted line | Should | Did |
|---|---|---|
| Lint is enforced by golangci-lint. | fail | failed |
| Integration tests are CI-enforced (`go test -tags=integration`). | fail | failed |
| Integration tests are blocking: the Unit Tests job runs them. | fail | failed |
| Integration tests are enforced by `make test-integration`. | fail | failed (no CI job runs it) |
| Load tests are enforced by `make load`. | fail | failed (not a make target) |
| Lint is enforced by the `Go Lint job`. | fail | failed (job name inside a longer span) |
| Lint is checked by `golangci-lint` and Go Lint and `depguard`. | fail | failed (prose between two spans is not read as a span) |
| Secrets are checked by the compiler. | fail | failed |
| Integration tests are enforced by `go test -tags=integration` in `ci.yaml`. | fail | failed |
| Lint is enforced by make lint. | fail | failed |
| Lint is enforced by `make lint` (no workflow calls it). | fail | failed (no CI job runs it) |
| Lint is enforced by `make  lint-arch extra`. | fail | failed |
| Integration tests are blocking (`go test -tags=integration`, run by the `Unit Tests` job). | fail | **passed**: one job span passes the line, true or not (disclosed Trade-off 1; N2) |
| Integration tests are enforced in the `test` job. / ... (see `build`). | fail | **passed**: common-word job ids (N2) |
| Nothing here is enforced; review-enforced only, but CI-enforced by golangci-lint. | fail | **passed**: Review-enforced exempts the whole line (N4) |
| Gofmt is enforced by `Docker Build`. | fail | **passed**: Trade-off 1 |
| Lint is enforced by the `Go Lint` job. / Layers are CI-enforced (`make lint-arch`). / ``Go Lint`` (double backticks). / `make pr-body-check`. / `govulncheck`. / the `branch-name-check` job. / `go lint` (case). / `make claims-check`. | pass | passed |

Separate runs: a `workflow_dispatch`-only workflow whose one job has `if: false` and runs `make test-integration` makes "Integration tests are blocking (`make test-integration`)." pass (`25 claim(s), 0 failing`, N3). An empty `CONTRIBUTING.md` with an empty `docs/standards/` gives `0 claim(s), 0 failing`, exit 0 (N6). A workflow folder with only an empty workflow file fails every claim (`24 claim(s), 24 failing`), the safe direction.

### Every claim at the head is true

All 24 claim lines at `5240369` were checked against the code they name:

| Lines | What they say | True? |
|---|---|---|
| `CONTRIBUTING.md:38` | context-first partly CI-enforced by `Go Lint`: revive `context-as-argument`, contextcheck, noctx | yes: `.golangci.yml:25-26, 34, 94`; `ci.yaml` `lint` runs `golangci-lint run ./...` |
| `CONTRIBUTING.md:162-166`, `docs/standards/GO.md:175, :329` | layer rules by arch-go through `make lint-arch` in the `Architecture` job | yes: `ci.yaml` `arch` runs `make lint-arch` |
| `CONTRIBUTING.md:167` | substrate gate by the `no-aws` job and `make check-no-aws` | yes: `ci.yaml` `no-aws` runs `./scripts/check-no-aws.sh` |
| `CONTRIBUTING.md:170-172, :186`, `:279` | depguard rules `franz-go-kgo`, `franz-go-sr`, `go-redis`, `firestore`, `secretmanager` in `Go Lint` | yes: `.golangci.yml:45-60` |
| `CONTRIBUTING.md:338` | `branch-name-check` CI job | yes: `branch-name.yaml` |
| `CONTRIBUTING.md:531` | `terraform fmt`, `tflint`, `trivy`, `terraform validate` all CI-blocking | yes, when `terraform/` changes (`ci.yaml` `terraform`, `dorny/paths-filter`); passes the check only because `terraform validate` equals the job name (N2) |
| `docs/standards/GO.md:173` | compiler-enforced privacy, the `Build` job compiles every command | yes: `go build -v ./cmd/...` |
| `docs/standards/GO.md:189, :269` | contextcheck and govet `composites` in `Go Lint` | yes: govet `enable-all: true`, only `fieldalignment` disabled |
| `docs/standards/GO.md:247` | gofmt reported by `golangci-lint run` in `Go Lint`; `make fmt` = `golangci-lint fmt` | yes: `.golangci.yml:140-143` formatters; `Makefile:39-41`; U1 settled per PR body (golangci-lint v2.6.2) |
| `docs/standards/TERRAFORM.md:138, :147` | tflint in `Terraform Validate` when `terraform/` changes | yes: `terraform/.tflint.hcl` enables `terraform_documented_variables`, `terraform_typed_variables`, `terraform_documented_outputs`; job runs `tflint --recursive` |
| `docs/standards/TERRAFORM.md:154` | `terraform.tfvars` Review-enforced | yes (exempt) |
| `CONTRIBUTING.md:560`, `docs/standards/GO.md:243` | describe the check | yes, matching `scripts/claims_check.py` except the N2 edge |

Non-claim rewrites: `CONTRIBUTING.md:32` (unit tests only), `:543` (integration not a CI stage), the GO.md test table ("Runs in CI today?"; `test/` does not exist at the head), `GO.md:473`: all true.

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Claims check script, fixtures, `make claims-check`, in `ci-local`, `ci-fast` and a CI job | `scripts/claims-check.sh`, `scripts/claims_check.py`, `scripts/tests/claims-check.test.sh` + fixtures, `Makefile`, `.github/workflows/claims-check.yaml` | yes |
| 2 | Red fails on the unfixed docs, CI run linked; green passes | red 1 with run 47605253958; red 2 local; green `5240369` 24/0, fixtures 20/0; reproduced here | yes |
| D | Documents: C1, C5, C12 (U1), C16, C18, C20; CONTRIBUTING:32, :534-547; GO.md:227; CONTRIBUTING and GO.md document the check | C1 `CONTRIBUTING.md:38`; C5 `:265`; C12 `GO.md:247`; C16 GO.md test table; C18 `GO.md:473` and `CONTRIBUTING.md:543` (now `make dev`); C20 `TERRAFORM.md:154`; CONTRIBUTING:32 unit tests only; stage 5 rewritten; GO.md:227 has no go-arch-lint (fixed by #111). CONTRIBUTING "Enforcement claims" and the GO.md pointer match the code, apart from the N2 edge. The CI/CD Pipeline list (stages 1-18, every PR workflow) has no `claims-check` entry (N7) | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | no | every How Tested claim links a commit or run, or carries `(no link: reason)`; the rule's link goes to the issue rather than the decision comment, and the red 2 sentence overstates what the run shows (N1) |
| K1 Fail closed | no repeat | every listed case refuses with its own message; empty workflow, empty CONTRIBUTING and empty `docs/standards/` are accepted but only in the safe direction or with nothing to check (N6) |
| K2 `make` inherits `MAKEFLAGS` | no | no script in the diff calls make; the workflow calls `make claims-check` on a runner |
| K3 A failed step stops what follows | no | `claims-check.sh` captures `docker run`'s status and maps it |
| K4 Check after the thing exists | no | n/a |
| K5 `$()` in values passed to make | no | the `claims-check` recipe has no `$` |
| Public-artifact rule (PR body) | no | no local paths, vault paths or wiki-link brackets in the PR body |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | The PR body says red 2's fixtures "fail 18 of 20 against the previous check, including the bare linter, the backticked script, the original `go test -tags=integration` claim...". Every one of those 18 fails as an exit 2 refusal (`can't read /repo/.golangci.yml`), not because the old check accepted the line. The red is real in substance (old logic plus old config: `12 claim(s), 2 failing` on `bare`), but the sentence describes a different run. The "rule decided on the issue" link points at the issue, not the decision comment | red 2 reproduction above | say the 18 refuse for the missing config, and that the old logic with its config accepts 6 of the 8 bare lines; link issuecomment-7452150477 |
| N2 | nice-to-have | A command can still count when its text equals a job name or id: `terraform validate` matches the job "Terraform Validate" (names are compared lower-cased), and job ids that are common words (`test`, `build`, `lint`, `terraform`, `docker`) make any line pass. `CONTRIBUTING.md:531` passes only through the `terraform validate` collision, against the section's own "a bare tool or command never counts". A job span also passes a line whose other half is false ("(`go test -tags=integration`, run by the `Unit Tests` job)"), the disclosed Trade-off 1 | `check_line` in `scripts/claims_check.py`; planted lines above | compare job names case-sensitively; rewrite `CONTRIBUTING.md:531` to name the `Terraform Validate` job; add `-tags=integration` and the `conformance`/`contract`/`e2e`/`chaos` tags to `NOT_RUN` |
| N3 | nice-to-have | A job that never blocks a PR still counts: a `workflow_dispatch`-only workflow, a `schedule`-only one, or a job with `if: false` that runs `make <target>` makes "blocking (`make <target>`)" pass. Hypothetical today (every workflow runs on `pull_request`) | scratch run with a dispatch-only `if: false` job: `25 claim(s), 0 failing` | count only jobs in workflows triggered on `pull_request`, or note the limit in Enforcement claims |
| N4 | nice-to-have | "review-enforced" anywhere exempts the whole line, so a mixed line's CI half is never checked. `docs/standards/GO.md:267` (Context propagation: "Partly CI-enforced: `contextcheck` ... that part is review-enforced") names no job and passes only through the exemption, while its twin `CONTRIBUTING.md:38` was rewritten to name `Go Lint` | planted line above; `GO.md:267` at `5240369` | name the `Go Lint` job on `GO.md:267`; consider exempting only lines whose sole claim word is Review-enforced |
| N5 | nice-to-have | The spec still describes the superseded D2 (c) (config-derived tool names from `.golangci.yml`, `.tflint.hcl`, workflow scripts); the amendment and follow-ons live only on the issue | `docs/work/89/spec.md` Proposed solution 1 and Decision table | add a Decision row and changelog line citing the amendment and issuecomment-7452150477 |
| N6 | nice-to-have | K1 edges still open from attempt 1 N3 (now without `.tflint.hcl`): an empty workflow file, an empty `CONTRIBUTING.md` and an empty `docs/standards/` are accepted (`0 claim(s), 0 failing`, exit 0); there is no unreadable-workflow fixture. All in the safe or nothing-to-check direction, and CONTRIBUTING's fails-closed list doesn't promise them | scratch runs above | refuse an empty `CONTRIBUTING.md` and a `docs/standards/` with no `.md`; add an unreadable-workflow fixture |
| N7 | nice-to-have | CONTRIBUTING's CI/CD Pipeline list enumerates every PR workflow (stages 12-18 are separate workflows) but has no `claims-check` entry; the new Enforcement claims section right below documents it | `CONTRIBUTING.md:536-556` at `5240369` | add stage 19 (`claims-check`, separate workflow, not yet required) |

No critical or important findings. Attempt 1's F1, F2 and F3 are fixed. Attempt 1's N1 and N2 are moot (tool names and scripts no longer count; `make pr-body-check` passes); N3 carries on as N6; N4 is partly addressed (the PR body now says table cells are not read; "7 to 0" is still not context's 7).

## Raise the bar (not blocking)

- The fence toggle still treats a `~~~` inside a backtick fence as closing it; track the opening fence's character and length.
- A true sentence naming go-arch-lint as retired fails; the marker covers it, and one line in Enforcement claims would say so.
- The GO.md test table quotes `go test -race ./...`; the job runs `go test -race -coverprofile=coverage.txt -covermode=atomic ./...`. Quote "(`go test -race`)" to avoid drift.
- `make_calls` takes the argument of `make -C dir target` (`dir`) as a target, and `TARGET` reads `VAR ::= x` as a target `VAR`; neither occurs today.
- Red 2 would read more clearly if its fixtures had kept the old config files for the red commit only, so the red failed on the lines it is about.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (N2 and N7 are edges, not mismatches of the promised content)
- [ ] Head still green after this commit: pending (all 23 check runs green on `5240369` before it)

**Verdict: PASS.** F1-F3 from attempt 1 are fixed; seven nice-to-haves listed.

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 2 of PR #117 against #89. |
