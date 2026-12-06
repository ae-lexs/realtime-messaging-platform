---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#113
created: 2026-12-06
---

# Work item #113: review against the ticket

**Spec source:** issue #113 (https://github.com/ae-lexs/realtime-messaging-platform/issues/113), spec `docs/work/113/spec.md` (spec template v0.1), context packet `docs/work/113/context.md`, decisions A1-A4 (https://github.com/ae-lexs/realtime-messaging-platform/issues/113#issuecomment-7452392950), review attempt 1 findings (https://github.com/ae-lexs/realtime-messaging-platform/issues/113#issuecomment-7452660713). **Diff:** PR #118 (https://github.com/ae-lexs/realtime-messaging-platform/pull/118), `513408d...22aaaa3` (main at 513408d is the merge base; commits 9544d5a red, d0861c1 green, a9fa00e fix, 6509d18 red attempt 2, 91ff53c green attempt 2, 22aaaa3 `versions.sh` in plain bash after the rebase on #112).
**Reviewer:** fresh-context Claude reviewer, 2026-12-06, context given: spec, context packet, decisions comment, attempt 1 review, diff, PR body, CI, the factory's review template, stage contract, lenses, K1-K5 and public-artifact standard. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: D5, D6 and the appetite cited from #89 (https://github.com/ae-lexs/realtime-messaging-platform/issues/89#issuecomment-7450327543); A1-A4 decided by the agent and recorded on #113 |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: items 1, 2, 3, D, all pre-merge, each naming its artifact |

**Grade:** usable as is. The test plan's "commented `@latest` ignored" fixes that a comment line is not read; N2 below is the edge of that choice.

## Diff stat

`git diff --stat 513408d...22aaaa3`: 55 files, +715 / -56.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Versions file | `versions.env` | yes |
| Dockerfiles | `docker/toolbox.Dockerfile`, `docker/dev.Dockerfile` | yes |
| CI | `.github/workflows/ci.yaml`, `.github/workflows/claims-check.yaml` | yes |
| Scripts | `scripts/pin-check.sh`, `scripts/pin_check.py`, `scripts/lib/versions.sh`, `scripts/arch-check.sh`, `scripts/govulncheck.sh` | yes |
| Tests | `scripts/tests/pin-check.test.sh`, `scripts/tests/versions.test.sh`, fixtures under `scripts/tests/fixtures/pin-check/` (now with `quoted-hash` and `duplicate-name`) | yes |
| Build | `Makefile` | yes |
| Docs | `CONTRIBUTING.md`, `docs/standards/GO.md` | yes |

Nothing in `internal/`, `cmd/`, `terraform/`. No ADR changed.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| 9544d5a | `pin-check: 16 file(s), 30 refused` on `main`'s files (29 `@latest`, 1 `stable.txt`); reproduced in attempt 1 | yes: d0861c1 changes the readers |
| 6509d18 | Reproduced by this review from `git archive 6509d18`: `pin-check.test.sh` 14 passed, 3 failed (`@latest after a quoted #`, `a literal version after a quoted #`, `a name defined twice`); `versions.test.sh` 6 passed, 1 failed (`a name defined twice refuses: status 0 … v1.76.0`) | yes: 91ff53c holds the fix |

## Attempt 1 findings, re-checked

| # | Attempt 1 finding | Now | Result |
|---|---|---|---|
| F1 | A `#` inside quotes cut the line and hid an `@latest` install | `scripts/pin_check.py`: `@latest` and `stable.txt` are tested on the whole non-comment line, and `strip_comment` cuts before parsing `go install` only at an unquoted, unescaped `#` that starts a word. Adversarial table below: 26 planted lines; every `@latest` on a non-comment line is refused; quoted, escaped, unbalanced, `${X#y}`, `$#`, `a#b`, `;#`, YAML single- and double-quoted scalars, exec-form `RUN [...]` all read safely. Two shell forms the scanner models differently (`$'…'`, quotes nested in `"$( … )"`) can hide a literal version, not `@latest` (N1) | **fixed** |
| F2 | A name defined twice was accepted; readers disagreed | `pin_check.py` (`versions`) refuses a repeat, exit 2 with both line numbers; `scripts/lib/versions.sh` (`version`) counts matches and returns 2 on more than one. Fixture `duplicate-name` in both test files. Checked by this review: `BUF_VERSION=v1` then ` BUF_VERSION=v2` (leading space) is refused by the pin check too | **fixed** (the Dockerfiles and CI still rely on the pin check for this, as attempt 1's N6 noted) |
| F3 | Image builds unevidenced | PR body How Tested: both `docker build --pull --no-cache` exit 0, with the tool versions read back from each image; built at a9fa00e, stated as local builds with no link. This review checked the stated premise: `git diff a9fa00e 22aaaa3 -- docker/ versions.env` changes only comment lines of `versions.env`, so the built inputs equal the head's. The body is honest about what it is (a local build, at an earlier commit, why that is equivalent); verify re-runs both builds on the merge commit | **fixed** |
| F4 | CONTRIBUTING claimed "every tool version" | `CONTRIBUTING.md` Tool versions: "Every Go tool's version, and kubectl's, lives in one file", and lists Terraform (both places), tflint, terraform-docs and the uv image as pinned where used; the check's out-of-scope sentence names them and the non-`go install` forms. `versions.env`'s header says the same | **fixed** |

Adversarial runs (`check_line` of `scripts/pin_check.py` at 22aaaa3, `names={AIR_VERSION}`):

| Planted | Result |
|---|---|
| `RUN echo "see #1" && go install x@latest` | refused |
| `RUN echo "a #b" && go install x@v1.2.3`; same with `'a #b'`; `"a \" #b"` | refused (literal) |
| `RUN echo "unbalanced #x && go install x@v1.2.3` | refused (unbalanced quotes read whole) |
| `RUN echo \#x …`, `echo a#b …`, `true;#c …`, `echo ${X#pre} …`, `echo $# …`, `echo "a"#b …` | refused |
| `run: "echo \"#\" && go install x@v1.2.3"`, `run: 'echo "#" && go install x@v1.2.3'`, `run: 'it''s #x' && go install …` | refused |
| `RUN ["sh","-c","echo #1 && go install x@v1.2.3"]` | refused |
| ``RUN echo "`echo "#"`" && go install x@v1.2.3`` | refused |
| `RUN echo 'a\' #b' && go install x@v1.2.3` | passes, correctly: the shell ends the quote at the second `'`, so the rest is a comment |
| `run: echo $'a\' #' && go install x@v1.2.3` | passes (N1: in bash `\'` escapes inside `$'…'`) |
| `RUN echo "$(echo " #")" && go install x@v1.2.3` | passes (N1: quotes nest inside `$( )`) |
| workflow `run: \|` with `echo "first line` then `# still inside the quotes" && go install x@latest` | passes, 0 refused (N2: bash runs it, checked with `bash`) |
| `go install x@"v1.2.3"`, `"x@v1.2.3"`, `x@$AIR_VERSION$X`, `x@${AIR_VERSION}-rc` | refused |
| `versions.env` with CRLF line ends, or ` BUF_VERSION=v1` (leading space) | pin check passes; `versions.sh` refuses (exit 2); CI's `grep '^[A-Z]…='` skips the indented line (N3) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| 1. `versions.env` at the root, one `NAME=vX.Y.Z` line per tool (11 named) | `versions.env`: BUF, PROTOC_GEN_GO, PROTOC_GEN_GO_GRPC, PROTOC_GEN_GRPC_GATEWAY, PROTOC_GEN_OPENAPIV2, GOLANGCI_LINT, ARCH_GO, GOVULNCHECK, AIR, DELVE, KUBECTL; values unchanged since attempt 1, where each was checked against proxy.golang.org `@latest` (grpc-gateway at `go.mod`'s v2.30.0) | holds |
| 2. Both Dockerfiles `COPY versions.env` and source it in the installing `RUN` (A2) | `docker/dev.Dockerfile` (5 `RUN . /tmp/versions.env && …`), `docker/toolbox.Dockerfile` (kubectl and Go-tools `RUN`s); kubectl no longer reads `stable.txt` | holds |
| 2. CI adds the file to `$GITHUB_ENV` in each installing job; `buf-action` takes the version | `.github/workflows/ci.yaml`, "Load tool versions" in each job that installs; `buf-action` takes `BUF_CLI_VERSION` (`BUF_VERSION` without `v`, a9fa00e, justified in attempt 1); `test -n` stops an empty value | holds (justified deviation) |
| 2. `govulncheck.sh` and `arch-check.sh` read the file and fail closed (exit 2) | `scripts/lib/versions.sh` (`version`), now plain bash with no `grep`/`sed`, so a failing external tool can't read as "no such line"; `arch-check.test.sh` 11/0 (including #112's failing `awk`/`sed` cases), `govulncheck.test.sh` 34/0, `versions.test.sh` 7/0 | holds |
| 3. `scripts/pin-check.sh` refuses `@latest`, `stable.txt`, and a `go install` not at `@${NAME}`/`@$NAME` with NAME in the file (literal refused) | `scripts/pin_check.py` (`check_line`, `strip_comment`); adversarial table above | holds (N1, N2 edges) |
| 3. Fails closed on missing or empty `versions.env` or no file | fixtures `missing-versions`, `empty-versions`, `bad-versions`, `unsafe-versions`, `duplicate-name`, `no-docker`, `no-workflow` | holds |
| 3. `make pin-check`; a step in `claims-check`; fixtures in `make script-test` | `Makefile` (`pin-check`, `ci-local`, `ci-fast`, `script-test`), `.github/workflows/claims-check.yaml` (two steps) | holds |
| 4. GO.md:273, CONTRIBUTING.md:48 say where versions live; CONTRIBUTING.md:573 and GO.md:329 point to `versions.env`; CONTRIBUTING documents the check | `docs/standards/GO.md:273`, `:329`; `CONTRIBUTING.md:48`, Tool versions section, govulncheck paragraph | holds |
| 5. Out of scope: Go, Action versions, gcloud, service base tags | unchanged | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | `versions.env`; both Dockerfiles, CI, govulncheck.sh, arch-check.sh read it | claims 1-2; CI green on 22aaaa3 (22 checks pass, run https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47664132236) | yes |
| 2 | `scripts/pin-check.sh`, fixtures, `make pin-check`, a step in claims-check; red on `main`'s files, green on head | red 9544d5a and 6509d18 reproduced; this review at 22aaaa3: `scripts/pin-check.sh` `17 file(s), 0 refused` exit 0, `pin-check.test.sh` 17/0, `versions.test.sh` 7/0; CI claims-check pass (https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/47664132200) | yes |
| 3 | Both images build locally with the pins | PR body How Tested: both builds exit 0 at a9fa00e, tool versions read back; `docker/` and `versions.env` values unchanged since (checked) | yes (re-run in verify on the merge commit) |
| D | Documents: GO.md:273, :329; CONTRIBUTING.md:48, :573; CONTRIBUTING documents the check | all updated and matching the code; the "every tool" overclaim is gone. One wording nit: "as the shell reads it" is an approximation (N1, N2) | yes |

Measurement plan: refused lines 30 (`main`) to 0 (head), confirmed locally and in the head's claims-check run.

Checks run by this review at 22aaaa3 (tree from `git archive`): `scripts/tests/pin-check.test.sh` 17 passed, 0 failed; `scripts/tests/versions.test.sh` 7/0; `scripts/tests/arch-check.test.sh` 11/0; `scripts/tests/govulncheck.test.sh` 34/0; `scripts/pin-check.sh` 17 files, 0 refused; `scripts/claims-check.sh` 23 claims, 0 failing; `scripts/pr-body-check.sh` on the PR body PASS (2 `(no link: …)` escapes); `scripts/adr-amendment-check.sh 513408d 22aaaa3`: no ADR changed.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code changed |
| L2 A PR claim without a link to its source | no (minor note) | every claim links a commit, file at the head SHA, decision or check run; local runs and builds use the allowed `(no link: …)` escape and say so. "logs in the work item" points to logs a public reader can't open (N5) |

## Known failure classes

| Class | Hit? | Where |
|---|---|---|
| K1 Fail closed on unexpected input | no | missing, unreadable, empty, malformed, unsafe and duplicated `versions.env` all refuse in both readers; a folder in place of the file refuses; a failing external tool can no longer read as "no line" (22aaaa3). N3 is a pin check that accepts a shape the readers reject, which then fails loudly, not open |
| K2 `make` inherits `MAKEFLAGS` | no | no script calls make |
| K3 A failed step stops what follows | no | CI load step under `bash -e` with `test -n`; `version … \|\| exit 2`; `done < file \|\| { …; return 2; }` in `versions.sh`; `pin-check.test.sh && versions.test.sh` |
| K4 Check after the thing exists | no | |
| K5 `$()` in values passed to make | no | `pin-check:` takes no variables |

## Public-artifact check

`scripts/public-artifact-check.sh` (with the operator's deny file) on the PR #118 body, the #113 issue body, and both #113 comments (issuecomment-7452392950, issuecomment-7452660713): clean, exit 0 each. PR #118 has no conversation comments. No local paths or vault references in the diff.

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | `strip_comment` models single quotes, double quotes and backslash, not bash's `$'…'` (where `\'` escapes) or quotes nested inside `"$( … )"`. In both, the scanner sees an unquoted ` #` the shell doesn't, cuts there, and a later `go install x@v1.2.3` (literal) is not read. `@latest` and `stable.txt` are still refused on those lines, since they are tested on the whole line, so D6's core promise holds; only A4's literal refusal has the gap, and both forms are rare. CONTRIBUTING's "as the shell reads it" overstates slightly. Fix if wanted: treat `$'` and `$(` as "read the rest whole" (fail safe), with a fixture | adversarial rows `$'a\' #'` and `"$(echo " #")"` | open |
| N2 | nice-to-have | A comment line (`#` first after trimming) is never read, by spec ("commented `@latest` ignored"). Inside a multi-line double-quoted string in a workflow `run: \|` block, a line starting with `#` is not a comment to bash, so `echo "first line` / `# still inside the quotes" && go install x@latest` runs `@latest` and passes the check (0 refused; `bash` ran the second line's command). Docker strips such lines as comments, so only workflows are exposed, and the form needs the install on the same physical line as the `#`. Worth a line in CONTRIBUTING's scope sentence, or carry quote state across lines | planted workflow above; `pin_check.py` (`main`, `if line.startswith("#")`) | open |
| N3 | nice-to-have | The pin check trims each `versions.env` line before matching, so it accepts CRLF line ends and an indented `NAME=value` that `scripts/lib/versions.sh` refuses (exit 2) and CI's `grep -E '^[A-Z]…='` skips (an unset name; `go install pkg@` then fails). Every reader fails loudly, not open, but the "shape the pin check accepts" (`versions.sh` header) isn't quite the shape the readers accept. Fix: match `ENTRY` on the raw line, and refuse `\r` | runs on `crlf.env` and `lead.env` (table above) | open |
| N4 | nice-to-have | Carried from attempt 1 N1: the Dockerfile comments still say "`make pin-check` refuses an install that doesn't [source it]". It doesn't; a `RUN` that forgets to source passes the check and fails the build loudly. The PR body's Trade-offs now says so; the comments in `docker/dev.Dockerfile` and `docker/toolbox.Dockerfile` still overclaim | comment above `COPY versions.env` in both Dockerfiles | open |
| N5 | nice-to-have | How Tested says the red runs and build logs are "recorded in the work item"; only `docs/work/<id>/review.md` is committed for work items (`docs/work/112/` holds only `review.md`), so a public reader can't open them. Honest as stated; committing the two build summaries (or the version read-backs) with the review would make F3's evidence checkable | PR #118 body, How Tested | open |
| N6 | nice-to-have | Carried from attempt 1 N4: `docker/toolbox.Dockerfile` copies `versions.env` before the apt and gcloud layers, so any version bump re-runs the slowest layers. Move the `COPY` to just before the kubectl `RUN` | `docker/toolbox.Dockerfile` | open |

## Raise the bar (not blocking)

- The "Load tool versions" step is repeated in five jobs of `ci.yaml`; a local composite action would keep the copies from drifting (and the pin check could scan `.github/actions/` too).
- A Renovate or Dependabot custom manager over `versions.env` would turn the pins into reviewed bump PRs.
- The adversarial table in this review and attempt 1's could become a regression fixture set for `check_line`.
- Making `claims-check` a required check (attempt 1 N6) is what turns the pin check from advice into a gate for the Dockerfiles' sourcing safety.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: n/a until the review is committed (CI on 22aaaa3: 22/22 pass, https://github.com/ae-lexs/realtime-messaging-platform/pull/118/checks)

**Verdict: PASS.**

## Changelog

| Date | Change |
|---|---|
| 2026-12-06 | Review attempt 1 of PR #118 against #113: FAIL (F1-F4 important). |
| 2026-12-06 | Review attempt 2 of PR #118 against #113, head 22aaaa3: F1-F4 fixed; six nice-to-haves (N1-N6); PASS. |
