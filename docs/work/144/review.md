---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#144
created: 2026-12-11
---

# Work item 144: review against the ticket

**Spec source:** issue #144 and its spec comment (issuecomment-7629760664), spec template v0.1 (spec stage output, `docs/work/144/spec.md` in the work item). **Diff:** PR #147, `e34980a...70d65d5` (merge-base with `main` is `e34980a`; the head merges `origin/main` into the branch, which was based on `f9e4198`).
**Reviewer:** fresh-context Claude reviewer, 2026-12-11, context given: the spec and its context packet, the diff, the PR body, the repo at the head, CI check runs, and review attempt 1 (`docs/work/144/review.md` at `2d734fd`). **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes: all seven, plus threat class (mistakes), phase and appetite |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: five rows, all `cited` (issue intent, context E3, review contract factory#125 and #134, Alexis's run prompt) |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: items 1 and 2 pre-merge, 3 test env (verify, paid window); row D "none" with a reason |

**Grade:** usable as is.

## Diff stat

`git diff --stat e34980a 70d65d5`: 9 files, +452 / -63.

| Area | Files | Inside the predicted set? |
|---|---|---|
| New helper | `scripts/lib/otp.sh` (+89) | yes |
| Five flow scripts | `scripts/auth-flow.sh`, `scripts/chat-flow.sh`, `scripts/listchats-flow.sh`, `scripts/m1.4-flow.sh`, `scripts/otp-reissue-probe.sh` | yes |
| Test | `scripts/tests/otp.test.sh` (+177) | yes |
| Make target | `Makefile` (`script-test` gains `otp.test.sh`; help line updated; merge kept both `otp.test.sh` and `openapi-check.test.sh`) | yes |
| Review artifact | `docs/work/144/review.md` (attempt 1) | not predicted, but it is the review stage's own artifact; not a finding |

Nothing under `internal/`, `cmd/` or `docs/adr/` (context prediction Pn holds).

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `7c4dbe1` (attempt 1) | Re-run by the reviewer at `7c4dbe1`: `otp.test: 0 passed, 17 failed`; 15 cases on `scripts/lib/otp.sh: No such file or directory`, the two `--since` cases on `grep: .../args: No such file or directory` (the stub was never called) | yes: parent of green `1bff693` (`git merge-base --is-ancestor`). `1bff693` also touches the test, deleting only an unused `OTHER=` variable (no assertion changed) |
| `295789c` (attempt 2) | Re-run by the reviewer at `295789c`: `otp.test: 18 passed, 2 failed`; `chat-flow.sh` and `listchats-flow.sh` fail with `rc=1 reads=3`. A manual run of `chat-flow.sh` at `295789c` with a failing stub `kubectl` prints `❌ could not read the chatmgmt log ...`, then `✅ user A registered ()`, B and C likewise, then goes on to step 2 | yes: parent of green `6017bb1`. The new "failing jq at the mark" case passes at red: it pins behaviour that already existed (attempt 1 N2), not a fix |

Green at the head: `bash scripts/tests/otp.test.sh` gives `20 passed, 0 failed` locally, and the CI `script-test` job on `70d65d5` logs `otp.test: 20 passed, 0 failed` ([job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48894517000/job/150369416059)).

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| `otp_mark PHONE [SINCE]` prints the newest delivery line for this phone's masked number, empty if none | `scripts/lib/otp.sh` (`__otp_last`, `otp_mark`): `jq` selects `msg == "otp delivery (log-only)"` and `phone == ***<last 4>`, prints the last match; masking matches `maskPhone` in `internal/chatmgmt/adapter/log_sms.go` (including `****` for 4 or fewer chars) | holds |
| A failed `kubectl logs` or `jq` at the mark is a refusal (2), never an empty mark (K1) | `__otp_last` returns 2 on either failure; `otp_mark` maps it to `FAILED CLOSED` and 2. Tests: "mark: a failed log read is refused", "mark: a failing jq is refused" | holds |
| `otp_wait PHONE MARK [SINCE]` polls every `OTP_POLL_SECONDS` (1) up to `OTP_WAIT_SECONDS` (30) for a line for this phone that differs from MARK and has a non-empty, non-`null` `otp`; prints it | `otp_wait`: `tries = wait / poll`, `line != mark`, `.otp \| strings`, refuses `null`; no sleep after the last poll. Non-numeric or zero settings refuse (2) | holds |
| A failed read while polling is "not yet"; at the cap, 1 with the reason | `if line="$(__otp_last ...)" && ...`: a failed read falls through to the next poll; after the loop, `no new OTP for ***NNNN ... after N polls, Ns apart` and 1 | holds |
| A stale line cannot be returned | Lines carry slog's `time` field (`internal/observability/logging.go`, default JSON handler), so two deliveries never compare equal. Within one `--since` window the newest line for the phone is either the marked one, a newer one, or none (an older one cannot become newest while the mark is still in the window). Every caller passes the same SINCE to mark and wait (see N2) | holds |
| Each script marks before the request and waits after it; `read_otp` and every `sleep 2` removed | auth-flow steps 1 and 3; chat-flow, listchats-flow, m1.4-flow `register`; otp-reissue-probe steps 1 and 5. `git grep read_otp 70d65d5` finds nothing; the remaining `sleep` calls under `scripts/` are port-forward waits, `inspect.sh`, and the probe's deliberate expiry wait | holds (seven reads, five scripts) |
| `otp-reissue-probe.sh` keeps its 10-minute window through SINCE | `otp_mark "${PHONE}" 10m` / `otp_wait "${PHONE}" "${MARK}" 10m` at both reads | holds |
| A failed OTP read stops the flow (attempt 1 F1) | chat-flow L105/L108/L111 and listchats-flow L66/L68/L70 assign `U="$(register ...)"`, then `read`, so `set -e` stops on a failed registration (m1.4-flow already did this). Test: both flows exit non-zero after one log read, with no "registered" line | holds |
| `otp.test.sh` in `make script-test` | `Makefile` `script-test`; CI `script-test` success on the head | holds |
| `bash -n` and shellcheck on the five scripts and the helper: no regressions | `bash -n` clean on all seven files. ShellCheck (`koalaman/shellcheck:stable -x`): `otp.sh`, `otp.test.sh`, auth-flow, chat-flow, listchats-flow, probe clean; `m1.4-flow.sh` has SC2064 (L46) and SC2034 (L104), both present at `e34980a` too. The diff removes listchats-flow's SC2034 on `TOKEN_B` | holds (no regression; see N1 on the PR body's wording) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | No script under `scripts/` reads the OTP after a fixed sleep; all five use `otp_mark`/`otp_wait` | `git grep -n -e read_otp -e 'otp delivery' 70d65d5` outside Go: only `scripts/lib/otp.sh`, its test, and `docs/features/sign-in.md` L153 (a manual operator hint, not a script) | yes |
| 2 | `otp.test.sh` passes in `make script-test` | CI `script-test` on `70d65d5`: success, `20 passed, 0 failed` | yes |
| 3 | First `make chat-flow` after a deploy passes with no re-run | test env, verify (paid window) | not a pre-merge item |
| D | Documents: none | The scripts' header comments changed with the code and match it (`otp.sh` header describes counted polls; each flow script's comment names mark-before, wait-after). `docs/features/sign-in.md` §6 tells an operator where the code is logged and does not describe the scripts' read; it stays true | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go in the diff |
| L2 A PR claim without a link to its source | no blocking hit | All 17 links resolve (each blob at `70d65d5`, `7c4dbe1`, `2d734fd`, each commit, the checks page, #144 and the spec comment, checked with `gh api`). Each claim either links a source that holds it or carries `(no link: reason)` with a true reason: red-1 "0 passed, 17 failed, 15 ... two `--since` ..." and red-2 "18 passed, 2 failed, ... 3 log reads ... went on to step 2" reproduced above; "about 30 s plus the calls' own time, with no sleep after the last poll" matches `otp_wait`; DoD and verify match the issue's "Done when" and the spec comment. One imprecision, N1. Live body equals the supplied `pr-body.md` (one trailing newline apart) |

## Known failure classes

| Class | Hit? | Where |
|---|---|---|
| K1 Fail closed on missing, unreadable or unexpected input | no | Missing phone refuses (2) in both functions; unreadable log or failing `jq` at the mark refuses (2); bad poll settings refuse (2); non-JSON lines, other messages, other phones, `otp: null` and non-string `otp` are skipped. A failed read while waiting is "not yet" by design (spec) and is bounded by the poll count. Fixtures exist for each |
| K2 `make` inherits `MAKEFLAGS` | no | the diff adds one recipe line to an existing target; no make invocation from scripts |
| K3 A failed step stops what follows | no defect | Every `otp_mark`/`otp_wait` call is `... \|\| fail`. The registration call sites stop through top-level `set -e` on an assignment (proven by the two flow tests); see N3 for the style point |
| K4 Check after the thing exists | no | the mark is taken before the request and the wait after it, which is the intended order; tests walk mark-then-wait |
| K5 `$()` in values passed to make | no | no values passed to make |

## Checks run

- `public-artifact-check.sh` on the PR body: `clean (1 input(s), 17 patterns)`.
- `adr-amendment-check.sh e34980a 70d65d5`: `no ADR changed between e34980a and 70d65d5`.
- CI check runs on `70d65d5`: all completed `success`; two `pr-body-check`/`pr-title-check` runs `cancelled` were superseded by later successful runs of the same checks on the same head.

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have (L2 precision) | *How Tested* bullet 3 says "ShellCheck is clean". `m1.4-flow.sh`, which the diff changes, still has two ShellCheck warnings (SC2064 L46, SC2034 `TOKEN_C` L104). Both predate the PR (same warnings at `e34980a`), so the spec's "no lint regressions" holds; only the sentence overstates it. CI does not run ShellCheck on `scripts/`, so no check backs the sentence | `docker run --rm -v "$PWD:/w:ro" -w /w koalaman/shellcheck:stable -x scripts/m1.4-flow.sh` at `70d65d5` and at `e34980a` | PR body only: "ShellCheck adds no warnings (two in `m1.4-flow.sh` predate this PR) (no link: a local run)" |
| N2 | nice-to-have (carried from attempt 1 N3, not addressed) | `otp_mark` and `otp_wait` take SINCE separately. With a shorter window at the mark than at the wait, the mark can be empty while the wait sees an older line for the phone and returns that stale OTP. No caller does this today: every pair passes the same window | `scripts/lib/otp.sh` header; callers in `otp-reissue-probe.sh` (both `10m`) and the other four (both default) | Document "pass the same SINCE to both" in the header, or carry the window inside the mark |
| N3 | nice-to-have (K3 "write it so") | The six registration call sites stop on failure by top-level `set -e` on `U="$(register ...)"`, the form K3's "write it so" column advises against (K3's test removes errexit; these lines would then continue). It works as written, and the two flow tests prove it with the scripts as they are. Every instance: `chat-flow.sh` L105, L108, L111; `listchats-flow.sh` L66, L68, L70 (`m1.4-flow.sh` L99-L105 predates the PR) | head `scripts/chat-flow.sh`, `scripts/listchats-flow.sh` | Optional: `U="$(register ...)" \|\| exit 1` at each site |
| N4 | nice-to-have (cosmetic, carried from attempt 1 N6) | `m1.4-flow.sh` L76-L77 has two adjacent comments saying the same thing ("OTP from the pod log, as scripts/chat-flow.sh does." and "OTP reads: otp_mark before the request, otp_wait after it (#144).") | head `scripts/m1.4-flow.sh` | Optional tidy-up |

Every instance of each kind is listed in one pass: N1 is the only PR-body claim found imprecise; N3 names all six new call sites.

No critical or important findings. Attempt 1's F1 (registration failure did not stop chat-flow and listchats-flow) and F2 (wait duration wording) are fixed: F1 by `6017bb1` and its tests, F2 in the PR body's *Trade-offs* and in `otp_wait` (counted polls, no trailing sleep, message names the polls). Attempt 1's N1, N2, N4 and N5 are also addressed.

**Safety:** no finding lets a stale OTP be accepted, a failure pass, or input be misread under the mistakes threat class. N2 could return a stale OTP only if a future caller passed different windows to the mark and the wait.

## Raise the bar (not blocking)

- Read every chatmgmt pod, or the pod the port-forward reaches: `kubectl logs deployment/chatmgmt` picks one pod per call. During a rollout, a mark read from one pod and a wait read from another could see different histories; for the same phone the wait could then return a line from an earlier step of the same run. The verify that follows would refuse a consumed OTP, so the flow fails rather than passes, but the error would mislead. `replicas: 1` (`k8s/base/chatmgmt.yaml`) keeps the window short.
- Give each `kubectl logs` poll a `--request-timeout`, so a hung API call cannot stall the wait without bound.
- A static check in `script-test` that every `/otp/request` under `scripts/` is preceded by `otp_mark` and followed by `otp_wait`, so a new flow script cannot bring the fixed sleep back.

## Gate

- [x] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (row D: none; script header comments match)
- [ ] Head still green after this commit: to be checked on the commit that adds this file (current head `70d65d5`: all checks success)

**Verdict:** PASS.

## Changelog

| Date | Change |
|---|---|
| 2026-12-11 | Review attempt 2 of PR #147 against #144: PASS; four nice-to-have findings (N1-N4). |
| 2026-12-11 | N1 taken up in the PR body only: the ShellCheck claim now names the files attempt 2 changes and the two warnings `m1.4-flow.sh` already has on `main`. N2-N4 stay out (nice-to-haves never become issues). |
