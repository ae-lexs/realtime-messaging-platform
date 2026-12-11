---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#70
created: 2026-12-11
---

# Work item 70: review of the evidence PR #133 (fresh context)

# Work item 70: review against the ticket (evidence PR #133)

**Spec source:** issue #70 (`docs/work/70/spec.md` as given). **Diff:** PR #133, `ffdb080...9aadada` (one commit, `9aadada0b6f59fb044ece43842142f43aadf2614`).
**Reviewer:** fresh-context subagent, 2026-12-10, context given: spec, verify report, diff, PR body; also read the repo at `ffdb080` and used `gh` read-only. **Attempt:** 1

**Verdict:** PASS

The content passes: no critical or important findings. **The merge gate is not met yet:** the head is not green. `govulncheck` fails on the head (run 48693926924) with GO-2026-7051 and GO-2026-7052 in `golang.org/x/net@v0.62.0`. The advisory DB is dated 2026-12-10T21:46:02Z, after `main`'s last green `govulncheck` (on `ffdb080`, 2026-12-10T04:40Z). This PR changes only two `.log` files, so the failure doesn't come from this diff. It is tracked in #136 (open, `needs-human-approval`). Merge once #136 is resolved and the check re-runs green.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | yes |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | yes: D1 a, D2 a and F5 are cited to issue comments |
| Definition of done: each item tagged and naming an artifact; Documents row present | yes: items 1 to 4 plus D. This PR serves **item 4** ("Measurements 1 and 2 on the next deploy", test env, artifact "an evidence log under `docs/artifacts/evidence/`") |

**Grade:** usable as is. Items 1 to 3 and D are pre-merge items of PR #72, and they are out of scope for this evidence PR.

## Diff stat

| Area | Files | Inside the predicted set? |
|---|---|---|
| `docs/artifacts/evidence/` | `errmap-context-repro.log` (+31), `errmap-context-load.log` (+64) | yes. DoD item 4 names this directory |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| n/a | evidence-only PR, with no code or tests | n/a |

## Claims checked against the diff

| Claim (PR body / verify.md) | Where it holds | Result |
|---|---|---|
| 30 `ListChats` at a 40 ms client deadline plus a warm-up, all 30 `DeadlineExceeded` at the client | `errmap-context-repro.log` L13–L15: `warm-up call (10 s deadline): OK`, `map[DeadlineExceeded:30]` | holds (see N1 on wording) |
| Server `OK` +30, `CANCELLED` +1, `INTERNAL` +0, `DEADLINE_EXCEEDED` +0 | repro log L9–L10: before = no series. L20–L22: after = `CANCELLED` 1, `OK` 30, nothing else. 30 OK = warm-up + 29 of the 30 short calls; 29 + 1 = 30 | holds |
| Measurement 1 uses the spec's exact query | repro log L9 and L20 match the spec's measurement plan row 1 character for character | holds |
| Baseline `INTERNAL` +2 (Window 1) | repo `docs/artifacts/evidence/internal-repro.log` @ `ffdb080`: `OK +29, INTERNAL +2, DEADLINE_EXCEEDED 0` for 31 calls, commit `a8cb861` | holds |
| 1,439 operations, none lost | load log L15–L21: 240+239+240+240+240+240 = 1,439. `tmp/loadgen/main.go` L181–L183 prints every op/code key, so a non-OK code would appear; none does. No port-forward restart lines | holds |
| The gRPC tile is 0 for every RPC over 15 min, `ListChats` included despite its `CANCELLED` | load log L52–L55. The expression matches the tile's gRPC query in `terraform/modules/dashboards/golden-signals.json.tftpl`, with `rate_window`=15m: `CreateChat`, `GetChat`, `ListChats` = 0. The 15m window from 01:53:22Z covers the repro (01:40:55Z) | holds |
| The REST tile is 0 for every RPC | load log L50–L51: the tile's REST numerator (`increase` of `5..` over 15m) returns no series, so every REST ratio is 0. The REST ratio expression itself was not evaluated (N2) | holds |
| No `INTERNAL` on any RPC; no REST 5xx, 499 or 504 | load log L27–L31 (gRPC status counts: OK and CANCELLED only) and L32–L49 (REST codes: 200, 201, 400, 401, 403, 404 only) | holds |
| gRPC `ListChats` 270 = 240 load + 30 repro | load log L30 vs L17 and repro log L22 | holds (a consistency check across the two logs) |
| Window 1 "2, then 13 more" `INTERNAL` | `internal-repro.log` @ `ffdb080`, "2 in load 1, 13 more in load 2" | holds |
| `dashboard-check.sh` pins all four codes in CI | `scripts/dashboard-check.sh` L53–L58 @ `ffdb080`: DEADLINE_EXCEEDED in, CANCELLED out, 504 in, 499 out | holds |
| `ffdb080` contains PR #72 | `git merge-base --is-ancestor d4266a8 ffdb080`: true. PR #72's merge commit is `d4266a8d09c2…` | holds |
| Logs redacted; gitleaks passed | see Redaction. CI `gitleaks` passed on the head (run 48693926829) | holds |

## Redaction (public repo)

- `public-artifact-check.sh` with the vault deny file: **clean** on `pr-body.md`, `errmap-context-repro.log` and `errmap-context-load.log` (17 patterns each, exit 0).
- A manual grep of both logs found no IPv4 addresses, `eyJ` JWTs, `AIza`/`ghp_` keys, emails (`@`), digit runs of 10 or more (phones, project numbers, billing IDs), UUIDs, `id-NN` labels or `localhost:port`. The only "project"/"token" hits are the redaction header lines.
- Identifiers that remain are harmless: metric and RPC names, timestamps, the commit SHA and a Docker Compose run-container suffix (`toolbox-run-f3a314ba622e`, random per run).
- No leak found.

## PR body links (lens L2)

All 7 distinct URLs return 200: the `ffdb080` commit, issues #70 and #47, PR #72, `internal-repro.log` and `dashboard-check.sh` at `ffdb080`, and claude.com/claude-code. Every checkable claim has a link or a `(no link: reason)` with a reason a reader can judge. The PR body as given matches the live body (`gh pr view 133`).

## Definition of done

| # | Item | Evidence | Met? |
|---|---|---|---|
| 4 | Measurements 1 and 2 on the next deploy, in an evidence log under `docs/artifacts/evidence/` | the two logs in this diff. Measurement 1 uses the spec's exact query and gives `INTERNAL` +0. Measurement 2 uses the tile's gRPC expression and the REST numerator over 15m during a load | yes, on merge |
| D | Documents: `docs/features/README.md` | delivered by PR #72, not by this PR | n/a here |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | the diff has no code |
| L2 A PR claim without a link to its source | no | every claim links its source or gives a `(no link: reason)` |

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | The PR body says "30 `ListChats` calls … plus one warm-up call, all `DeadlineExceeded` at the client". "All" reads as if it covers the warm-up, but the warm-up returned `OK`. | `pr-body.md` How Tested, bullet 1; repro log L13 | PR body edit: "…all 30 `DeadlineExceeded` at the client; the warm-up returned `OK`" |
| N2 | nice-to-have | Two descriptions say more than the log shows: (a) "the server-fault tile's … REST expressions are 0": only the REST numerator was evaluated, not the REST ratio; (b) verify.md row 2 says "plus status counts, over 15m", but the two status-count queries are cumulative counter values since the process started, not 15-minute windows. The conclusions still hold. | `pr-body.md` How Tested bullet 2; load log L23 header and L58–L59 "Reading"; verify.md measurement row 2; load log L26, L32 (no `increase`/`[15m]`) | wording: "REST 5xx count over 15m is 0" and "status counts since the deploy" |
| N3 | nice-to-have | An empty query result appears only as a bare `###` header in the load log. A reader can't tell "no series" from a missing output. The repro log annotates its empty result. | load log L50, L51 | annotate `# (no series: 0 for every RPC)` in future captures |
| N4 | nice-to-have | The repro log has no `# exit: … finished:` line for the client run, unlike `internal-repro.log` and the load log. | repro log L12–L16 | record the exit line in future captures |

## Raise the bar (not blocking)

- **Reproducibility:** both commands run `tmp/deadline-repro.sh` and `tmp/golden-load.sh` (and `tmp/loadgen`). `tmp/` is gitignored (`.gitignore` L40), so a public reader can't see the procedure the evidence depends on. The same was already true of `internal-repro.log`. Consider promoting the repro and the load into `scripts/`.
- **Evidence index:** `docs/artifacts/evidence/README.md` indexes 13 of 34 logs and has not been updated since #32. The two new logs, `internal-repro.log`, the golden-load logs and all of M1.4 are missing from it. That README also promises a "database and region" provenance header, which these logs (and `internal-repro.log`) don't carry. Both gaps predate this PR. A follow-up could index the logs and either align the header or the README.
- **Link the CI gitleaks run:** in How Tested bullet 3, the gitleaks claim could link the CI `gitleaks` check run on the head instead of `(no link: a local hook run)`.
- **Untested paths:** a live server-side `DEADLINE_EXCEEDED` and a REST 499 remain unobserved; this is stated honestly as a limit. A deliberate slow-handler or short-deadline-over-REST step in a future train would close it.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (row D belongs to PR #72; not applicable here)
- [x] Public-artifact check passes on the PR body (and on both logs)
- [ ] Head green: **no**. `govulncheck` fails (https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48693926924), and the cause is outside this diff (new x/net advisories, #136). All other checks pass, including `CI Passed`, `gitleaks`, `pr-body-check` and `claims-check`. The earlier `assignee-check` and `pr-title-check` failures were superseded by green re-runs.

## Changelog

| Date | Change |
|---|---|
| 2026-12-10 | Review attempt 1 of PR #133 against #70 (DoD item 4). |
