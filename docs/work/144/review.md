---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#144
created: 2026-12-11
---

# Work item 144: review against the ticket (attempt 1, fresh context)

**Spec source:** `docs/work/144/spec.md` (spec template v0.1), with `docs/work/144/context.md` and the red/green logs `red-execute-1.log`, `green-execute-1.log`. **Diff:** PR #147, `main...1bff693576d3925cd8f8ae4a4c9d004f72b52c10` (base `f9e4198`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-11. Given the spec, the context packet, the diff and the PR body. It also read the repo at the PR head (`1bff693`, read-only worktree) and `main` (`f9e4198`), ran the test, `bash -n` and shellcheck, and used `gh` read-only. **Attempt:** 1

**Verdict:** FAIL

The helper is correct: the mark/wait logic, the masking, the `--since` windows and the fail-closed mark all hold up, and the test proves the contract. The PR fails on two important findings. In `chat-flow.sh` and `listchats-flow.sh`, the `fail` calls the diff adds to `register` run inside `$(...)` under `read <<<`, so they do not stop the script (F1, K3 repeat; the pattern is older than this PR). The PR body says the wait is "30 s at most" and "fails fast", which the code does not do (F2, fixable in the PR body only). Neither finding is a safety finding: no stale OTP is ever accepted, and the flow still exits non-zero later.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. Evidence records point to context E1-E3, which hold them. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. All five rows are `cited` (#144 intent, context E3, factory#125 and #134, the 2026-12-11 run prompt). |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Items 1-2 are pre-merge and item 3 is test env, each with an artifact. Row D says "none" with a reason. |

**Grade:** usable as is. One silent gap: the spec says the step "fails with the current message" but does not say that a failure inside `register` must stop the script. Two of the four `register` callers don't stop (F1).

## Diff stat

`git diff --stat f9e4198...1bff693`: 8 files, +259 / -57.

| Area | Files | Inside the predicted set? |
|---|---|---|
| the five scripts | `scripts/{chat-flow,auth-flow,listchats-flow,m1.4-flow,otp-reissue-probe}.sh` | yes (context Pn) |
| new helper | `scripts/lib/otp.sh` | yes |
| its test | `scripts/tests/otp.test.sh` | yes |
| make | `Makefile` (`script-test` gains `otp.test.sh`; help text) | yes |
| `internal/`, `cmd/`, `docs/adr/` | none | yes. Nothing outside the prediction. |
| work item | `docs/work/144/` | not in the diff yet. Expected: the review stage commits `review.md`. |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `7c4dbe1` (adds only `scripts/tests/otp.test.sh`; `git ls-tree 7c4dbe1 scripts/lib/` has only `tmp.sh` and `versions.sh`) | `red-execute-1.log`: 0 passed, 17 failed, exit 1. Re-run by this reviewer from `git archive 7c4dbe1`: the same 0/17. 15 cases fail on `scripts/lib/otp.sh: No such file or directory`, and the two `--since` cases on `grep: .../args: No such file` (kubectl was never called) | yes. `7c4dbe1` is the parent of `1bff693`. From red to green the test loses one line only: the unused `OTHER=` variable. No assertion changed. |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| Five copies of `read_otp` and seven reads after a fixed sleep (P1, P2) | `main` diff hunks: `read_otp` removed from all five scripts. Seven `sleep 2` + `read_otp` pairs replaced: chat-flow 1, auth-flow 2, listchats-flow 1, m1.4-flow 1, probe 2 | holds |
| No script under `scripts/` reads the OTP after a fixed sleep (DoD 1) | head `grep -rn "otp delivery\|read_otp" scripts` matches only `lib/otp.sh` and its test. The remaining `sleep` calls in the five scripts are port-forward waits and the probe's expiry wait (L97) | holds |
| `otp_mark` prints this phone's newest delivery line; a failed `kubectl` or `jq` returns 2, never an empty mark (K1) | `lib/otp.sh` `__otp_last`: `kubectl ... \|\| return 2`, `jq ... \|\| return 2`. `otp_mark` maps that to `FAILED CLOSED`, exit 2. Test "mark: a failed log read is refused" | holds (the `jq` failure path is untested: N2) |
| `otp_wait` polls for a line for this phone that differs from MARK and carries a non-empty, non-null `otp`; a failed read is "not yet"; returns 1 at the cap | `otp_wait` loop: `if line=... && [[ -n line && line != mark ]]`, then `jq -r '.otp \| strings'`, empty or `null` skipped. Tests: third poll, stale, other phone, null, non-JSON, failed read | holds. "Up to 30 s" holds as 30 polls, not as 30 s (F2, N1). |
| Masked form matches the server | `log_sms.go` `maskPhone`: `len<=4` gives `****`, else `***` + last 4. `__otp_masked` is the same, byte for byte | holds |
| A new line differs from the mark | the JSON handler keeps `time` at millisecond precision (`observability/logging.go` `InitLogger`: `slog.NewJSONHandler`, `ReplaceAttr` only redacts keys, and no key pattern matches `otp`). Two deliveries for one phone differ in `time`, and almost always in `otp`. Mark and poll both go through the same `jq -c`, so they compare the same canonical form | holds |
| Mark before the request, wait after it, at every read | auth-flow step 1 (L80-L86) and step 3 (L114-L117). chat-flow, listchats-flow and m1.4-flow `register`. Probe step 1 (L78-L81) and step 5 (L101-L105). The step 5 mark is taken after step 3's reissue-while-live, so a line step 3 may log can't be taken for OTP #2 | holds |
| `otp-reissue-probe.sh` keeps its 10-minute window | probe L78/L81/L101/L105 pass `10m` to both `otp_mark` and `otp_wait`. Every caller passes the same window to both calls, which keeps the logic correct: with one window, a poll sees either the mark, a newer line, or nothing (a mark that aged out takes every older line with it) | holds |
| Sourced correctly in a live run | `chat.sh` L174/L188 and `auth.sh` L167/L183 run `docker compose run ... toolbox bash scripts/<x>.sh`. The toolbox mounts the repo at `/app` with `working_dir: /app` (`docker-compose.yaml` L17-L27), so `${BASH_SOURCE%/*}` is `scripts` and `scripts/lib/otp.sh` resolves. No script `cd`s before the source line | holds |
| A failure fails the step "with the current message" | auth-flow, m1.4-flow (`U="$(register ...)"`, assignment, so `set -e` stops) and the probe stop. chat-flow and listchats-flow don't stop (F1) | **does not hold** in two scripts |
| `otp.test.sh` in `make script-test` (DoD 2) | `Makefile` L211. CI `script-test` log: `scripts/tests/otp.test.sh` … `otp.test: 17 passed, 0 failed` ([job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48843806085/job/150190589703)). Re-run locally: 17/17, exit 0 | holds |
| `bash -n` and shellcheck clean on the five scripts and the helper | `bash -n`: all seven files exit 0. `koalaman/shellcheck:stable -x`: three warnings (listchats SC2034; m1.4 SC2064 and SC2034), the same three as on `main` (`git archive f9e4198`), none new | holds |
| No ADR touched | `git diff --name-only f9e4198...1bff693 \| grep -c docs/adr` = 0. CI `adr-amendment` passes ([job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48843806303/job/150190590933)) | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | No fixed-sleep OTP read; all five scripts use `otp_mark`/`otp_wait` | Claims table, rows 1, 2 and 7 | yes |
| 2 | `otp.test.sh` passes in `make script-test` | CI `script-test` pass on `1bff693`; every check on the head passes (`gh pr checks 147`, 22 of 22) | yes |
| D | Documents: none | Right. The only doc that mentions the delivery line is `docs/features/sign-in.md` L153 ("the code is in the pod log, `jsonPayload.msg="otp delivery (log-only)"`"), an operator note that this diff leaves true. No doc describes the 2 s sleep or `read_otp`. The evidence logs record `bash scripts/chat-flow.sh` invocations, which still work | yes |

DoD 3 (first `make chat-flow` after a deploy passes) is verify, in a paid window. It is not checked here.

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | shell only, no key types |
| L2 A PR claim without a link to its source | yes | *Trade-offs* bullet 3: "30 s at most … fails fast", linked to `otp.sh`, which does neither (F2). *Rollout* bullets 2-4 link sources that don't hold the claim (N4). *How Tested* bullet 1 slightly overstates the red output (N5). |

Known failure classes:

| Class | Hit? | Where |
|---|---|---|
| K1 fail closed | no | `otp_mark` refuses on a failed `kubectl` or `jq`. An empty mark only means "no line for this phone in the window", which is safe (see the window row above). Only the `jq` failure has no test (N2). |
| K2 `MAKEFLAGS` | no | the diff runs no make |
| K3 a failed step stops what follows | **yes** | chat-flow.sh L106, L108, L110; listchats-flow.sh L65, L66, L67 (F1) |
| K4 check after the thing exists | no | every wait follows its request |
| K5 `$()` in make values | no | the Makefile line is a plain recipe line |

Other gate checks:
- **Public artifacts:** `public-artifact-check.sh` on the PR body (same as the live body, `diff` empty), on issue #144's body and on its one comment (7629760664): each `clean (1 input(s), 17 patterns)`, exit 0.
- **Links:** all 13 distinct URLs in the PR body return 200. The spec comment backs "poll would return the previous OTP at once", the one-pass sweep and the DoD. #144 backs "no rollout status step".

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important (K3) | In `chat-flow.sh` and `listchats-flow.sh`, a failed OTP read does not stop the flow. `register` runs in `$(...)` inside `read -r A B <<<"$(register ...)"`, and the status of `read` is that of `read`, not of the substitution. So the `fail` calls the diff writes into `register` (the new `otp_mark ... \|\| fail` and the `otp_wait ... \|\| fail`) exit only the subshell. The script prints `❌ no OTP found ...`, then `✅ user A registered ()`, registers B and C (each up to another 30 polls), and fails later at an unrelated step with a misleading message. No stale OTP is accepted, and the run still ends non-zero, so this is not a safety finding. The pattern is older than this PR: on `main`, chat-flow's `register` already failed this way, and listchats-flow didn't check the OTP at all. But the diff adds new `fail` lines that rely on it, and the spec and PR body promise the step fails. Every instance: **chat-flow.sh L106, L108, L110; listchats-flow.sh L65, L66, L67.** `m1.4-flow.sh` L99-L105 already has the fix, with the comment "an assignment, so set -e stops on a failed registration". | Reproduced under bash 3.2 and `bash:5`: a function that calls `fail` inside `read -r U T <<<"$(register A)"` prints the failure and continues with `U=[] T=[]`; the same call as `X="$(register B)"` exits 1. | Back to execute. Use m1.4-flow's pattern at the six call sites: `U="$(register "${PHONE_A}" flow-a)"; read -r USER_A TOKEN_A <<<"${U}"`. Optionally add a script test that greps for `<<<"$(register`. |
| F2 | important (L2) | The PR body's *Trade-offs* bullet 3 says "The wait is 30 s at most, then the step fails with the existing message, so a broken SMS path still fails fast", linking `otp.sh`. The linked code does neither. (a) The cap is `tries = OTP_WAIT_SECONDS / OTP_POLL_SECONDS` polls, and each poll is one `kubectl logs` call (a GKE API round trip) plus a 1 s sleep, including one after the last poll. Wall time is about 30 × (1 s + kubectl latency), not 30 s. (b) In chat-flow and listchats-flow the step doesn't fail (F1). | Measured: a stub `kubectl` that takes 1 s, with `OTP_WAIT_SECONDS=5`, gives rc 1 and 12 s elapsed (about 11 s after the mark), with the message "after 5s" | Fix in the PR body only, no new commit: "at most 30 polls, 1 s apart; each poll is one `kubectl logs` call, so a dead SMS path fails in roughly 30-60 s". Re-state "fails" once F1 is fixed. |
| N1 | nice-to-have | Linked to F2, in the code: the timeout message says "after ${wait}s" and the header says "for up to OTP_WAIT_SECONDS", but neither is wall time. The loop also sleeps once more after the last failed poll. | `lib/otp.sh` `otp_wait` | Use a `SECONDS` deadline, skip the last sleep, or word it as polls. |
| N2 | nice-to-have | The K1 row asks for a fixture for each refusal. The `jq` failure path in `__otp_last` (`\|\| return 2`) is not tested: no stub `jq` fails. | `scripts/tests/otp.test.sh` | Add a failing `jq` stub case for `otp_mark` (want 2). |
| N3 | nice-to-have | `otp_mark` and `otp_wait` take SINCE separately. With a shorter window at the mark than at the wait (for example 2m then 10m), the mark can be empty while the wait sees an older line for the phone, and that stale OTP would be returned. No caller does this today: every pair passes the same window. | probe L78/L81, L101/L105; the other callers use the default for both | Bundle the window into the mark, or document "use the same SINCE for both" in the helper header. |
| N4 | nice-to-have (L2) | *Rollout and verification* links sources that don't hold the claim. "Measurement plan: … baseline 1, expected 0" links the spec comment, which has no measurement plan (#144's body backs "needed a re-run"). "Flag: none …" and "Rollback criteria: revert if …" link #144, which states neither. | spec comment 7629760664; #144 body | PR body: link the source that holds each claim, or mark it `(no link: decided at execute)`. |
| N5 | nice-to-have (L2) | *How Tested* bullet 1 says every red case failed on "scripts/lib/otp.sh: No such file or directory". 15 of 17 did. The two `--since` cases failed on `grep: .../args: No such file`, a consequence of the same missing helper. | `red-execute-1.log` | PR body: "15 cases on …, the two `--since` cases because kubectl was never called". |
| N6 | nice-to-have | Cosmetic: chat-flow.sh L72-L73 leaves two blank lines where the `#` line was. Each script now has two adjacent comments saying the same thing ("The OTP comes from…" and "OTP reads: otp_mark before…"). | head `scripts/chat-flow.sh` L72-L77; auth-flow L66-L71 | Optional tidy-up with the F1 fix. |

Every instance of each kind is listed: F1 names all six call sites (auth-flow has no `register`; m1.4-flow and the probe assign at the top level). F2, N4 and N5 are all the PR-body claims found to be unsupported.

**Fixable in the PR body only:** F2 (wording; restate "fails" after F1 lands), N4, N5.

## Raise the bar (not blocking)

- Read every chatmgmt pod during a rollout: `kubectl logs -l <selector> --since=…` instead of `deployment/chatmgmt`, which picks one pod per call. If the pod kubectl picks differs from the one the port-forward reaches, the delivery line is never seen. The poll makes this less likely than before, because a terminating pod soon goes away, but not impossible.
- Give each `kubectl logs` poll a `--request-timeout`, so a hung API call can't stall the wait with no bound.
- `kubectl logs deployment/...` prints "Found N pods, using pod/…" on stderr on every poll when two pods exist, which can mean up to 30 noise lines. Consider `2>/dev/null` while polling (the mark keeps stderr).
- A static `script-test` check that every `/otp/request` in `scripts/` is preceded by an `otp_mark` and followed by an `otp_wait`, so a new flow script can't bring back the fixed sleep.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (F1, F2 open)
- [x] Every document in the definition of done updated and matching the code (none named; `docs/features/sign-in.md` L153 still holds)
- [ ] Head still green after this commit: every check passes on `1bff693` ([checks](https://github.com/ae-lexs/realtime-messaging-platform/commit/1bff693576d3925cd8f8ae4a4c9d004f72b52c10/checks)); re-check after the review commit

## Changelog

| Date | Change |
|---|---|
| 2026-12-11 | Review attempt 1 of PR #147 against #144: FAIL on F1 (K3, six call sites) and F2 (PR body, 30 s claim). |
