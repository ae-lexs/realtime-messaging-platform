# Work item 37: review attempt 2 on f20605a

**Spec source:** the spec (issue #37 and its decision comments; Alexis's answers of 2026-11-29 are authoritative: D1 = c, D2 = b failing closed, D3 = b in ae-lexs/ai-software-factory#36). **Diff:** PR #54, `main...f20605a` (base `6ee430e`; commits `22b12a4` red test, `560dedc` implementation, `f20605a` review-1 fixes).
**Reviewer:** Claude (factory review stage), 2026-11-29, spec, decisions, PR body and diff only, plus a read-only checkout of the head. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. Measurement plan is "none", with a reason (tooling change, no runtime metric). |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | The spec's concern table still shows D1-D3 as needs-human-approval because it was written before the gate. All three are answered on #37 (D1 c, D2 b failing closed, D3 b), so nothing is open. D1's "what changes if yes" already describes option c (the script stays opt-in; the factory side is ae-lexs/ai-software-factory#35). |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1-3 and D are pre-merge; item 4 (live check) is test-env, on #47. |

**Grade:** usable with the gap above (the concern table predates the answers; the answers on #37 close it).

## Diff stat

`git diff --stat origin/main...HEAD`: 5 files, 153 insertions, 5 deletions.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Script | `scripts/inspect.sh` (+30/-5) | yes |
| Test | `scripts/tests/inspect.test.sh` (new, 106 lines) | yes |
| Build | `Makefile` (`script-test` gains one line, help text updated) | yes |
| Docs | `docs/features/README.md` (Operating basics, one bullet) | yes |
| Evidence | `docs/work/37/red-1.log` | yes (the factory's red log) |

No file carries a `# shared-from:` header (grep over the changed files finds none). Nothing under `.github/`, no `docker-compose.yaml`, no `terraform/`. `scripts/adr-amendment-check.sh origin/main HEAD`: "no ADR changed".

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `22b12a4` | `docs/work/37/red-1.log`: 8 passed, 6 failed, exit 1. The six failures are the fail-closed cases and the host forward; the passes are the unset regression guards and the "set and in effect" cases. | yes (`22b12a4` before `560dedc`) |

The log records the attempt-1 test (14 cases). The current 20-case test was re-run here against `main`'s `scripts/inspect.sh` (`INSPECT=` pointed at `git show origin/main:scripts/inspect.sh`): 7 passed, 13 failed. All 13 failures are new behaviour (the four refusal scenarios times three assertions, and the host "set" forward); the seven passes are the unset guards and the "set and in effect" cases, which `main` satisfies because the stubs supply the variable. This matches the PR body. See N1.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| D1 c: opt-in in the script. `IMPERSONATE_SA` set impersonates; unset is unchanged | `scripts/inspect.sh:40-44`: `imp` is filled only when `IMPERSONATE_SA` is non-empty; the toolbox check is guarded by the same test at `:53` | holds |
| Unset mode byte-identical to `main` | `diff` against `main`'s script: the only executable changes are the empty `imp` array expanding to nothing (`:44`), the guarded block (`:53-59`, skipped when unset) and the usage range (`:169`). Test cases "unset: output is exactly as before", "unset: the calls are exactly as before" and "host, unset: the docker command is exactly as before" compare exact strings captured from `main`. Mutant m8 (always forward, possibly empty) is killed by the host-unset case. | holds |
| D2 b: the host forwards `CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT` (and `IMPERSONATE_SA`) into the toolbox run | `scripts/inspect.sh:41-44`; test "host, set: docker gets both variables, before toolbox" (exact command) | holds |
| Bash 3.2 safe with an empty array under `set -u` | `${imp[@]+"${imp[@]}"}` at `:44`. `/bin/bash` here is 3.2.57; the test invokes `bash` from `/usr/bin:/bin`. Mutant m7 (bare `"${imp[@]}"`) fails the host-unset case with an unbound-variable error, so the guard is load-bearing and tested. | holds |
| Both credential paths (the `TOKEN` mint and `gcloud logging read`) impersonate; no call site changed | `:61` and `:160` unchanged from `main`; tests "set: the token is minted as the viewer", "set: logs reads as the viewer" | holds (offline; live on #47) |
| Fail closed before ANY call, token mint included, for every subcommand | The check (`:53-59`) runs after the host branch and before `TOKEN=` (`:61`) and before the `case`, so it precedes every subcommand, including the usage path. It requires both the forwarded variable and gcloud's effective `auth/impersonate_service_account` to equal `IMPERSONATE_SA`. Tests cover `doc` and `logs`, four scenarios, each asserting exit 3, the message, and no `print-access-token`, `logging read` or `curl` in the call log. | holds |
| Refusal exit code and message | `exit 3` with "inspect: IMPERSONATE_SA is set but impersonation is not in effect (gcloud reports '...'); nothing was read" on stderr. 3 is distinct from usage (2) and the trace no-match (1). | holds |
| Host redaction of the refusal message | The toolbox's stderr goes through `2>&1` into the `sed` redaction (`:44-47`). Verified by hand with a stub `docker` that prints the refusal naming `v@proj-x.iam...` and exits 3: the host printed `v@PROJECT_ID.iam...` and exited 3 (`PIPESTATUS[0]`). Not covered by the test: N2. | holds |
| Usage text range matches the header | `sed -n '2,31p'` (`:169`); the header runs from line 2 to line 31, line 32 is `set -euo pipefail`. A usage run printed 30 lines, first "# Operator lookups...", last "# before any read. Unset, the script reads as the operator, as before." | holds |
| Header no longer calls the default mode read-only without qualification | `:5-7`: "By default that is read-only by promise (the operator's own account); with IMPERSONATE_SA it is read-only by credential" | holds |
| D3 not in this PR | No IAM or role change in the diff; ae-lexs/ai-software-factory#36 | holds |

### Discrimination (mutants written for this review)

`/bin/bash scripts/tests/inspect.test.sh` with `INSPECT=` pointed at each mutant of the head script:

| Mutant | Result |
|---|---|
| `main`'s script | 13 failed |
| m1: fail-closed block removed | 12 failed |
| m2: check only the forwarded variable | 3 failed ("property empty" scenario) |
| m3: check only gcloud's property | 3 failed ("variable not forwarded" scenario) |
| m4: check moved after the `TOKEN` mint | 4 failed (every "no token minted" assertion) |
| m5: refusal exits 1 instead of 3 | 4 failed |
| m6: host forwards only `CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT` | 1 failed |
| m7: bare `"${imp[@]}"` (no bash 3.2 guard) | 1 failed |
| m8: forward always, even when unset | 1 failed |

Every mutant is killed. Each case asserts what its name says; none passes vacuously (the "no token minted" check inverts grep's status correctly, and the exact-string cases compare whole outputs).

### What the offline stubs cannot prove

The stub `gcloud` echoes the variable back as the property, so the test cannot show that real gcloud (a) maps `CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT` to `auth/impersonate_service_account`, (b) reports that override through `gcloud config get-value`, or (c) applies it in `auth print-access-token` and `logging read`. The test file's header and the PR body both defer the live behaviour to #47, and #37 stays not done until then. The deferral is honest; one wording point is N3.

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Alexis answers D1-D3 on #37, attributed and dated | Decision comment on #37, 2026-11-29 (linked from the PR body) | yes |
| 2 | Red then green: `inspect.test.sh` fails on `main` and passes on the head | `22b12a4` red log; re-run here: 13 failed against `main`, 20/20 on the head; `make script-test` exit 0 (gitleaks-scan 7/7, hook-check 7/7, inspect 20/20) | yes |
| 3 | Unset mode byte-identical | The three exact-match unset cases; `diff` against `main`'s script | yes |
| 4 | Live check | #47 (test env) | not pre-merge |
| D | Documents: `scripts/inspect.sh` header; `docs/features/README.md` Operating basics | Header `:5-7` and `:26-31` describe the opt-in variable, the forwarded gcloud variable and the fail-closed exit; README bullet says "read-only by promise" by default and "read-only by credential" with `IMPERSONATE_SA`, and that it stops before reading if impersonation isn't in effect. Both match the code. `Makefile` help text names the new test. | yes |

Required checks on `f20605a`: 14/14 green (read by the orchestrator before this review).

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | The committed red log is from the 14-case test at `22b12a4`; the current 20-case test's failure against `main` (13 failed) is stated only in the PR body. | `docs/work/37/red-1.log`; re-run in this review | Fix: commit `docs/work/37/red-2.log` with the current test run against `main`'s script, or add one line to `red-1.log` naming the later run. |
| N2 | nice-to-have | Host-side redaction and exit-code propagation of the refusal are not tested; they hold by construction and by a manual run. | `scripts/inspect.sh:44-48`; `scripts/tests/inspect.test.sh:97-103` | Fix: one host case whose stub `docker` prints the refusal (naming `...@proj-x...`) to stderr and exits 3; assert `rc == 3` and that the output contains `PROJECT_ID` and not `proj-x`. |
| N3 | nice-to-have | The PR body says gcloud honouring the variable is unverified and that "the fail-closed check refuses if it doesn't". The check reads the property through `gcloud config get-value`; it shows the property layer resolved the override, not that each command applied it. Both rest on the same property system, so the residual gap is small, but the sentence slightly overstates what the check proves. The header's "which gcloud applies to every command" (`scripts/inspect.sh:29-30`) is the derived claim the spec flagged. | PR body, Verification; `scripts/inspect.sh:54` | Fix: on #47, assert the principal directly (the minted token's email via the token-info endpoint, and the `logs` read in the audit log) rather than relying on the property check. |

## Raise the bar (not blocking)

- No workflow runs `make script-test` yet (#52). Until it does, the 20 cases guard only local runs.
- The refusal could print the expected account next to the observed one ("want X, gcloud reports Y") to shorten a debugging round trip.
- Record the mutant table above in the test file's header or the work log, so a later change to the check can be re-validated the same way.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: to be read after the commit

**Verdict:** pass.

## References

- Issue #37 and its decision comments (the spec and Alexis's answers)
- Issue #47 (live check), issue #52 (CI for `script-test`)
- ae-lexs/ai-software-factory#35 (factory always sets `IMPERSONATE_SA`), ae-lexs/ai-software-factory#36 (read-only Trace role)
- Commits `22b12a4`, `560dedc`, `f20605a`; base `6ee430e`
- gcloud properties and their `CLOUDSDK_SECTION_NAME_PROPERTY_NAME` environment overrides: https://cloud.google.com/sdk/docs/properties
- `gcloud config get-value`: https://cloud.google.com/sdk/gcloud/reference/config/get-value

## Changelog

| Date | Change |
|---|---|
| 2026-11-29 | Review attempt 2 of PR #54 against #37, on `f20605a`. Pass; three nice-to-have findings. |
