---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#94
created: 2026-12-05
---

# Work item 94: review against the ticket

**Spec source:** issue #94, `docs/work/94/spec.md` (spec template v0.1) and its public parts (issuecomment-7441782595). **Diff:** PR #104, `origin/main...d6c0eaa` (e96ae83 red, 6825691 green, d6c0eaa CI fix).
**Reviewer:** fresh-context subagent, 2026-12-05, spec and diff plus the read-only repo at the PR head (`realtime-messaging-platform-wt/94`), the CI logs of runs 47545775345 and 47545376167, and the govulncheck v1.10.0 source in the `rmp-govulncheck-go-cache` module cache. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes; Flag and Rollback criteria present too (spec.md). |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes: D1 to D6 and appetite cited to Alexis, 2026-12-05 (decisions-comment.md, issuecomment-7439999325). |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes, with a drift: spec.md test plan row 3 and DoD 4 still name `scripts/tests/govulncheck-waivers.test.sh` and `scripts/govulncheck-waivers.*`, and DoD 1 omits `scripts/govulncheck_check.py`; the public parts (spec-public-comment.md) were updated to the real names, spec.md was not (F5). |

**Grade:** usable with the gaps above.

## Diff stat

`git diff --stat origin/main...d6c0eaa`: 9 files.

| Area | Files | Inside the predicted set? |
|---|---|---|
| CI | `.github/workflows/govulncheck.yaml` (new) | yes |
| Make | `Makefile` (target, `.PHONY`, `script-test`) | yes |
| Scripts | `scripts/govulncheck.sh`, `scripts/govulncheck_check.py`, `scripts/govulncheck-waivers.json` | yes |
| Tests | `scripts/tests/govulncheck.test.sh`, `scripts/tests/fixtures/govulncheck/{a30343f-8-called,9e25bd4-0-called}.json` | yes (under `scripts/`) |
| Docs | `CONTRIBUTING.md` | yes |
| `internal/`, `cmd/`, `terraform/`, `proto/`, `go.mod` | none | yes: no module versions changed (D3 (b)) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `e96ae83` (test and the two fixtures only, `git show --stat e96ae83`) | `red-1.log`: 0 passed, 29 failed, every case failing because `scripts/govulncheck.sh` does not exist. Right reason for a new check. The green commit 6825691 changed the test only to build waiver JSON through a `waiver()` printf helper; every case's values are unchanged (`git show 6825691 -- scripts/tests/govulncheck.test.sh`). | yes (e96ae83 → 6825691 → d6c0eaa) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| D1 (a): pinned image run by `scripts/govulncheck.sh`; Go 1.26 floating; govulncheck v1.10.0; buf and plugins at named versions | `scripts/govulncheck.sh:28-34` (`golang:1.26-bookworm`, `GOVULNCHECK_VERSION="v1.10.0"`, buf v1.76.0, plugin versions), `:72-76` (`go install …@version`); `Makefile` `govulncheck: scripts/govulncheck.sh`. `go.mod` has `go 1.26.0`, no `toolchain`, so no toolchain switch | holds |
| `buf generate` before the scan, working tree never written | `scripts/govulncheck.sh:65-79`: tree mounted `:ro`, copied to `/src` without `.git` and `gen/`, `buf generate` there; only `/out/scan.json` reaches the host. `proto/buf.gen.yaml` uses only local plugins | holds |
| D2 (b): called findings fail; imported-not-called listed, don't fail | `scripts/govulncheck_check.py:118-124,160-162,168-172,182-183`. "Called" = trace[0] has `function`; this matches govulncheck v1.10.0's protocol (`internal/govulncheck/govulncheck.go`, `Finding.Trace`: "For module level source findings … no symbol, position, or package information. For package level … no symbol or position information") | holds, except F1 |
| D2 (b): waiver only for no tagged fix (none or pseudo-version) | `govulncheck_check.py:47` `PSEUDO_RE = \d{14}-[0-9a-f]{12}$` (covers all three pseudo-version forms), `:181,184-185` | holds per finding; per OSV it is order-dependent (F1) |
| D2 (b): expired and unused waivers fail; waiver needs id, reason, issue link, expiry | `govulncheck_check.py:186-187` (valid through the `expires` day, UTC), `:191-192` (unused), `:92-114` (exact keys, non-empty strings, GO-ID, `https://github.com/O/R/issues/N`, real date, duplicates) | holds |
| Exit codes 0 / 1 / 2; fails closed on unreadable output (K1) | `govulncheck.sh:41-48,53,56,81-84,92-95`; `govulncheck_check.py:51-63,66-80,142-147,155-159`. A Python crash would exit 1 (fail, not pass) | holds |
| D4 (b): PR, push to `main`, weekly | `govulncheck.yaml:16-22` (`pull_request`/`push` to `main`, `cron: '17 6 * * 1'` = Monday 06:17 UTC); `permissions: contents: read`; `persist-credentials: false`; concurrency cancels only PR runs; `timeout-minutes: 20` (run took 2m23s) | holds |
| D5 (a): fourth exception documented | `CONTRIBUTING.md:579` (the other exceptions are at `:337`, `:345`, `:371`, `:511`) | holds |
| D6 (b): follow-up issue | #103 "ADR-013 §7.3: say what scans dependencies today", open, linked from #94's body (`gh issue view 94`, line 31) | holds |
| `make govulncheck` on the head exits 0 | run 47545775345 (`pull_request`, head d6c0eaa): "govulncheck: PASS (0 called vulnerabilities not waived, 0 waived)", GO-2026-5932 listed as imported, not called | holds |
| Negative control on a30343f names the 8 IDs | fixture `a30343f-8-called.json` holds 8 symbol-level findings (6443, 6603, 6610, 6611, 6612, 6617, 6974, 6975), each tracing to RMP code; the live run is a local one (no link, stated in the PR) | holds (from the fixture) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Script and make target, tool pinned per D1 (a) | `scripts/govulncheck.sh`, `scripts/govulncheck_check.py`, `Makefile:175-177` | yes |
| 2 | #100 merged first; `make govulncheck` exits 0 on the head | PR #101 merged as 4b8a4dc (`gh pr view 101`); run 47545775345 PASS | yes |
| 3 | CI job `govulncheck` green on the PR head | run 47545775345, job `govulncheck` success on d6c0eaa; `gh pr checks 104`: 19/19 pass | yes |
| 4 | Waiver file and fixture test (D2 (b)) | `scripts/govulncheck-waivers.json` (`[]`), `scripts/tests/govulncheck.test.sh`: 29 passed locally (this review) and in CI (run 47545775345) | yes |
| D | Documents: CONTRIBUTING.md list entry 17, §govulncheck, hook exception; #103 | `CONTRIBUTING.md:552,554-579`. Each statement checked against the code: Monday 06:17 UTC (cron), cache volume name (`govulncheck.sh:35`), copy of the tree incl. uncommitted changes (`:71`), pinned versions, exact waiver keys, expiry semantics, issue-link rule, tagged-fix refusal, unused failure, exception text: all true of the code. #103 open | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 A PR claim without a link to its source | yes | `pr-body.md`, Trade-offs bullets 1, 2, 4, 5 (F3) |

Known failure classes:

| Class | Hit? | Where |
|---|---|---|
| K1 fail closed | code: no; tests: partial | behaviour is closed for missing, empty, unexpected input; no fixture for an unreadable file (F6) |
| K2 MAKEFLAGS | no | no script in the diff runs `make`; CI calls `make govulncheck` directly with no `MAKEFLAGS` set |
| K3 a failed step stops what follows | yes | `scripts/govulncheck.sh:51-52`, `scripts/tests/govulncheck.test.sh:18` (F2). Every other step is checked (`:53`, `:56`, `:65-84`, `:88-95`); the in-container script runs under `set -euo pipefail` |
| K4 check after the thing exists | no | `scan.json` is judged after the scan step's exit is checked (`govulncheck.sh:81-91`) |
| K5 `$()` passed to make | no | the target takes no variables |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | **A waiver's tagged-fix test is decided by whichever finding for an OSV comes first.** `called.setdefault(osv, {"fixed": …})` keeps only the first symbol-level finding per ID, and `tagged_fix` is judged on that one. One OSV can cover several modules (the a30343f fixture has GO-2026-6974 in both `otel/sdk` and `otel/trace`), and govulncheck emits several symbol-level findings per OSV (`Finding` doc comment, govulncheck v1.10.0). **Failure scenario:** an advisory affects module A (pseudo-version only) and module B (tagged fix v1.2.0); RMP calls both; a waiver exists for the ID. If A's finding is first, the check passes and B's tagged-fix finding is silently waived, against D2 (b) "only for findings with no tagged fix". Swap the order and it fails. Reproduced: same two findings, same waiver, exit 0 in order A,B and exit 1 in order B,A. The printed line and fix hint also name only the first module. | `scripts/govulncheck_check.py:160-162,176-185`; command: `GOVULNCHECK_WAIVERS=…/w.json scripts/govulncheck.sh …/mixed-ab.json` → `PASS … 1 waived`, exit 0; `…/mixed-ba.json` → `waiver refused … has a tagged fix`, exit 1 (fixtures in the review scratch dir) | Fix: key called findings by (OSV, module) or keep a list per OSV; a waiver applies only if no called finding for that ID has a tagged fix; print every module. Add the mixed case to the fixture test, in both orders. |
| F2 | important | **K3: `mktemp -d` failure is not checked, and on bash 3.2 the cleanup then deletes the current directory.** `work="$(cd "$(mktemp -d)" && pwd -P)"`: if `mktemp` fails, bash 3.2 runs `cd ""` as a successful no-op, so `work` is the current directory and `set -e` does not fire; `trap 'rm -rf "${work}"' EXIT` then removes it. `#!/usr/bin/env bash` resolves to `/bin/bash` 3.2.57 on the owner's Mac, and `make govulncheck` and `make script-test` run from the repo root. **Failure scenario:** the temp volume is full or not writable; `make govulncheck` copies `waivers.json` into the repo root, mounts the root as `/out`, and on exit runs `rm -rf <repo root>`. The test script (`set -uo pipefail`, no `-e`) does the same at `:18`. Bash 5 (CI) refuses `cd ""`, so CI is safe. Low likelihood, destructive result. The pattern already exists in five scripts and three tests (`grep -rn 'mktemp -d)" && pwd' scripts`); this diff copies it into two new files. | `scripts/govulncheck.sh:51-52`; `scripts/tests/govulncheck.test.sh:18`; command: `/bin/bash -c 'set -euo pipefail; w="$(cd "$(false)" && pwd -P)"; echo "work=[$w]"'` → `work=[<cwd>]`, exit 0; `/usr/bin/env bash --version` → 3.2.57 | Fix in the two new files: `tmp="$(mktemp -d)" \|\| { echo "govulncheck: cannot create a temp dir" >&2; exit 2; }; work="$(cd "${tmp}" && pwd -P)" \|\| exit 2`. A follow-up issue for the eight existing copies. |
| F3 | important | **L2: checkable claims in the PR body's Trade-offs have no link.** Bullet 1: "Go floats at `1.26`, like the images RMP ships, because govulncheck judges the standard library by the Go that runs it" and "the job doesn't build the toolbox (gcloud, terraform, kubectl)"; bullet 2: "it fetches modules and the vulnerability database"; bullet 4: "a finding as called when its trace starts at a function, which is how govulncheck marks a symbol-level finding" (only the suppression claim is linked); bullet 5: the workflow-count claim (also wrong, F4). The repo's `pr-body-check` passed because it counts links per section. **Failure scenario:** a reader can't verify the one claim the whole check rests on (how "called" is decided) without reading govulncheck's source. | `pr-body.md`, Trade-offs; the sources exist: govulncheck `doc.go` (spec Context row), `internal/govulncheck/govulncheck.go` `Finding.Trace` at v1.10.0, `docker/*.Dockerfile:7` | Fix: link golang/vuln `cmd/govulncheck/doc.go` and `internal/govulncheck/govulncheck.go` at v1.10.0, the Dockerfiles, and `scripts/govulncheck.sh`. |
| F4 | nice-to-have | PR body says "A seventh workflow file, not a job in ci.yaml"; `govulncheck.yaml` is the ninth (main has eight). | `git ls-tree --name-only 9e25bd4 .github/workflows/` (8 files); head has 9 | Fix the number, or drop it. |
| F5 | nice-to-have | spec.md was not updated to the names the diff and the public spec use: test plan row 3 and DoD 4 say `scripts/tests/govulncheck-waivers.test.sh` and `scripts/govulncheck-waivers.*`; DoD 1 omits `scripts/govulncheck_check.py`. | `spec.md` Test plan, DoD 1 and 4, against `spec-public-comment.md` DoD 1 and 4 | Update spec.md to match. |
| F6 | nice-to-have | K1's test row asks for an unreadable fixture; the test covers missing, empty and wrong-shape waiver and scan files but not unreadable ones. The code refuses them (`cp` fails → exit 2 at `govulncheck.sh:53,56`; `read_text` → `die` at `govulncheck_check.py:60-61`), so this is test coverage only. | `scripts/tests/govulncheck.test.sh:64-89` | Add a `chmod 000` waiver-file case (skip when run as root). |

No critical findings.

## Raise the bar (not blocking)

- The scan path (no argument) has no automated test: the bug fixed in d6c0eaa showed up only in CI (run 47545376167, `rm: cannot remove …/src/gen/…: Permission denied`). A shim `docker` on `PATH` that exits 0, 1 and 3 would pin `govulncheck.sh:81-84` (any non-zero scan exit → exit 2) and the judging hand-off.
- Wrap `main` in `govulncheck_check.py` so an unexpected exception (for example a non-string `fixed_version` or `position`) exits 2 with a message, not 1 with a traceback; today it still fails, only with the wrong code.
- The CONTRIBUTING.md waiver example uses GO-2026-5932, a real ID that is imported, not called, on the head; copied as is it fails as "unused". A placeholder ID (`GO-YYYY-NNNN`) avoids that.
- Pin `UV_IMAGE` and the Go image by digest, or note why tags are enough. The Go image floats by decision (D1); the uv tag matches the other checks.
- The imported-not-called listing (`govulncheck_check.py:168-172`) also keeps one module per OSV; listing each module would show both `otel/sdk` and `otel/trace` for GO-2026-6974-style advisories.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (F1, F2, F3 open)
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: <check run link>


## Review attempt 2 (d6c0eaa..a14076b)

Fresh-context subagent, given the spec, the diff (`origin/main...a14076b` and `d6c0eaa..a14076b`), the PR body, attempt 1's findings, the lenses and K1-K5. Head a14076b = PR #104's head. Local `/usr/bin/env bash` is 3.2.57.

### Attempt-1 findings

| # | Status | Evidence |
|---|---|---|
| F1 | fixed | `govulncheck_check.py:165-167` keys findings by ID then module; `:186-199` decides the waiver over every called module. Two findings (A pseudo-version fix, B tagged v1.2.0), future waiver: exit 1 in order A,B and B,A, `waiver refused, GO-2026-5932 has a tagged fix (v1.2.0)`, both modules printed. No tagged fix in either: `PASS (… 1 waived)`, both listed. Expired waiver: both lines `waiver expired`. Red 4188d39 reproduced: 30 passed, 4 failed. |
| F2 | fixed (both new files) | `govulncheck.sh:54-57`, `govulncheck.test.sh:19-22`: mktemp on its own line, each step checked, trap after. On `/bin/bash` 3.2 from a sentinel folder with three mktemp shims (exit 1; exit 0, no output; a path that doesn't exist): `FAILED CLOSED, cannot create a temp folder`, exit 2, sentinel kept. The test file under a failing mktemp: exit 2, sentinel kept. CI run 47547974477 on a14076b: `PASS mktemp fails…`, 34 passed, scan PASS; 19/19 checks green. |
| F3 | fixed | Each Trade-offs link supports its claim at the cited lines (toolbox.Dockerfile L5-6; gateway.Dockerfile L7; golang/vuln v1.10.0 doc.go L17-19 and L10-13; govulncheck.go L159-165; golang/go#59507). Bullet 3 still unlinked (G4). |
| F4 | fixed | 9 workflows at a14076b, 8 on origin/main; body says "ninth". |
| F5 | fixed | `spec.md` test plan row 3 and DoD 4 name the real files; changelog row added. |
| F6 | open, not claimed | No `chmod 000` waiver-file test; the code refuses such a file. Test coverage only. |

PR body: no local path, vault path or wiki-link. The "nine older places (five scripts, four tests)" claim checks out (`git grep 'mktemp -d)" && pwd' origin/main -- scripts`).

### Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| G1 | nice-to-have | An advisory called in one module and only imported in another: the imported module is never printed (`:173` lists only `set(other) - set(called)`). Verdict correct (imported never fails, D2); output only. Predates attempt 2, but attempt 2 promises every module is printed. | called crypto (waived) + imported `example.com/b` (tagged v1.2.0): exit 0, `example.com/b` absent | List imported-only modules of a called ID too |
| G2 | nice-to-have | FAIL header's "problems" now counts module lines, not problems: one refused waiver over two modules is "2 problems" | `FAIL: 1 called vulnerabilities not waived, 2 problems:` | Count per ID, or call them lines |
| G3 | nice-to-have | Refused-waiver line on the module with no fix reads "has a tagged fix (v1.2.0)", so the reader can't tell which module to upgrade | same run as G2 | Name the module with the tagged fix |
| G4 | nice-to-have | L2: Trade-offs bullet 3 ("the weekly run surfaces it") has no link | PR body, Trade-offs 3 | Link the `schedule:` line of `govulncheck.yaml` |
| G5 | nice-to-have | "Green on 6825691" links the test at `blob/d6c0eaa` | PR body, How Tested 2 | Same SHA in label and link |
| G6 | nice-to-have | Docstring (`govulncheck_check.py:19-21`) and CONTRIBUTING.md Waivers still describe the rule per finding, not per ID across modules | read both | One sentence each |
| G7 | nice-to-have | The test file's own temp-folder guard, and the non-empty, is-a-folder guard in both files, have no automated test (correct by hand) | `govulncheck.test.sh:19-22,109-119` | Leave to #105 (`tmp.test.sh` over every helper user) |

No critical or important findings. No regression found: exit codes, PASS count (`len(waived_ids)`), unused-waiver logic, expired waivers across modules, a30343f negative control (8 IDs, 8 problems). K2, K4, K5 don't apply; K1 and K3 hold.

### Raise the bar (not blocking)

- stdout and stderr interleave in a combined log because Python buffers stdout off a terminal (predates attempt 2): `flush=True` or one stream.
- `scan_mode` isn't checked: a binary-mode scan's single-frame traces have a function and would count as called. Only a guard for reuse.
- The `doc.go` quote drops the quote marks around "go".
- F6: add an unreadable waiver-file case (K1 names "unreadable").

**Verdict:** 0 critical, 0 important, 7 nice-to-have (G1-G7) plus F6. F1-F5 fixed and verified. Ready for Alexis's merge.

## Changelog

| Date | Change |
|---|---|
| 2026-12-05 | Review attempt 1 of PR #104 against #94. |
| 2026-12-05 | Review attempt 2 of `d6c0eaa..a14076b` (fresh-context subagent): F1-F5 fixed; 0 critical, 0 important, G1-G7 nice-to-have. |
