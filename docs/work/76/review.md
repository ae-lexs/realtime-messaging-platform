---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#76
created: 2026-12-10
---

# Work item 76: review against the ticket

<!--
Review template v0.3 (v0.3: every instance of each kind of finding in one pass, #125). Lives at docs/work/76/review.md and is committed to the
Frontmatter: checked against schemas/review.schema.yaml (standards/artifacts.md).
Create the file with /factory-new (scripts/factory-new.sh review OWNER/REPO#N),
never by hand.
PR head before the merge (stages/review.md). Shape taken from RMP
docs/work/34/review.md and the review cycle on RMP #40 (attempt 1 failed
and went back to execute, so the Attempt field exists).

Rules:
- The reviewer is given the spec (the ticket) and the diff. State what else it saw.
- Every result cites a path, a commit, a check run or a command.
- Severity: critical (wrong or unsafe; blocks), important (a ticket promise not
  kept, a weakened check, a document not updated; blocks), nice-to-have (does not block).
- "Raise the bar" is separate: improvements beyond the ticket, never blocking.
-->

**Spec source:** issue #76 / #44 spec T4 (section "T4", Proposed solution row T4, Test plan row `chat-flow.sh` 5a/8b, measurement 3, DoD 5, D4-D7). **Diff:** PR #132, `7ec780a...32d35b2a86543f3a7d99987ef2b92557dc7a5880`.
**Reviewer:** fresh-context subagent, 2026-12-10, context given: spec, diff, PR body, red/green logs, head files read-only. **Attempt:** 1
**Verdict: FAIL.**

One important finding (F1, lens L2): the PR body says `bash -n` and shellcheck pass and points to the CI checks as the source, but no CI job runs either. The claim is true (re-run below), and only the PR description needs to change, with no new commit (`stages/review.md`, On fail, exception). The code and config are correct.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, across the two sources. Issue #76 has Problem, Decision, Change and Done when. The #44 spec's T4 section (spec-44 L150-L154) picks the Proposed solution row T4 (L55), Test plan row `chat-flow.sh` 5a/8b (L98), measurement 3 (L107) and DoD 5 (L120). Context is #44's. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. Every row in issue #76's Decision table is "cited" (D5 a, D7 a, D1 c, D2 b, D3 a, D4 a, D6, the order). The spec gate passed 2026-12-05 (spec-44 L12). |
| Definition of done: each item tagged and naming an artifact; Documents row present | DoD 5 is tagged "test env" and names `k8s/overlays/dev` and a `docs/artifacts/evidence/` flow log (spec-44 L120). T4 has no Documents row of its own: the ADR-006 §1.5 text for the flag-on shape is T2's (DoD 3) and is already at head (`docs/adr/ADR-006.md` L285-L292). |

**Grade:** usable as is.

## Diff stat

`git diff --stat 7ec780a...HEAD` in the head worktree: 2 files, +26 / -2.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Kubernetes dev overlay | `k8s/overlays/dev/kustomization.yaml` (+15) | yes (Proposed solution row T4: "`CHATMGMT_REST_ERROR_ENVELOPE=true` in `k8s/overlays/dev`") |
| In-repo client | `scripts/chat-flow.sh` (+11 / -2) | yes (row T4: "`chat-flow.sh` steps 5a and 8b assert `.error.code`") |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none. The red state is the base `7ec780a` | `red-execute-1.log`: the dev overlay rendered on `7ec780a` has no `CHATMGMT_REST_ERROR_ENVELOPE` (grep exit 1, 366 lines, 4 Deployments). `green-execute-1.log`: the render diff adds only that env entry. `jq -r .error.code` gives `null` on a flag-off fixture body, so the new assertion fails against a pod with the flag off | n/a. One commit, `32d35b2`. This is consistent with the spec: T4's only test is the live gate (spec-44 L98, L154), and no offline test exists that could fail first. The PR body says so (Trade-offs, first bullet) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| `CHATMGMT_REST_ERROR_ENVELOPE=true` in the dev overlay | `k8s/overlays/dev/kustomization.yaml` L11-L20 (a JSON 6902 patch targeting `kind: Deployment, name: chatmgmt`, `op: add` at `/spec/template/spec/containers/0/env/-`). I re-rendered it with `docker compose run --rm -T toolbox kubectl kustomize k8s/overlays/dev` (exit 0): rendered L128-L129 `- name: CHATMGMT_REST_ERROR_ENVELOPE` / `value: "true"`, inside the Deployment named `chatmgmt` (rendered L93), right after `REDIS_PASSWORD`. The output has 4 Deployments and the variable appears only once | holds |
| Lands on the chatmgmt container only | `k8s/base/chatmgmt.yaml` L38-L39: the Deployment has one container, `chatmgmt`, and no initContainers, so `containers/0` is that container. The `fanout`, `gateway` and `ingest` Deployments are untouched in the render | holds |
| The value reaches the config key the handler reads | `internal/config/config.go` L207-L208: the env provider lower-cases the name and maps `_` to `.`, so `CHATMGMT_REST_ERROR_ENVELOPE` becomes `chatmgmt.rest.error.envelope`, which binds to `ChatMgmtConfig.REST.Error.Envelope` (L67, L74, L82). `internal/config/config_test.go` L195-L211 `TestConfigRESTErrorEnvelope` covers "default off" and "on from env". `cmd/chatmgmt/main.go` L193 passes the field to `port.ServeMuxOptions`, and `internal/chatmgmt/port/rest_options.go` L17 passes it to `restErrorHandler` | holds |
| The base keeps the flag off | `grep -rn REST_ERROR k8s/` finds only `k8s/overlays/dev/kustomization.yaml:19`. A Go bool's zero value is false, and the "default off" subtest checks it | holds |
| `scripts/deploy.sh`'s render pipeline still works | `scripts/deploy.sh` L87-L96 pipes `kubectl kustomize k8s/overlays/dev` through `sed` substitutions for placeholders. The new entry contains no placeholder. Running the chatmgmt image `sed` on the head render changes only rendered L130 (the image line), as before | holds |
| Step 5a asserts `.error.code` `NOT_MEMBER` | `scripts/chat-flow.sh` L173-L175. Trace: GET `/v1/chats/{id}` as C goes in-process (`cmd/chatmgmt/main.go` L203, `RegisterChatMgmtServiceHandlerServer`), then `ChatHandler.GetChat` (`internal/chatmgmt/port/chat_handler.go` L101-L103), then `ChatService.GetChat`, which reads the chat (it exists) and then calls `requireMembership` (`internal/chatmgmt/app/chat_service.go` L345, L480-L492). A missing membership wraps `domain.ErrNotMember`. `errmap.ToGRPCError` keeps it through `domainStatusError.Unwrap` (`internal/errmap/grpc.go` L142-L159). `envelopeFor` (`internal/chatmgmt/port/rest_error.go` L57-L67) takes `errmap.ToHTTPError`'s code, `NOT_MEMBER` (`internal/errmap/http.go` L51). `ErrNotMember` and `ErrForbidden` are separate sentinels (`internal/domain/errors.go` L18-L19), so the earlier `ErrForbidden` row (http.go L50) does not match. Field name: `restError.Code` is tagged `json:"code"` (rest_error.go L47), and `Marshal` puts it under the key `error` (L95), so `.error.code` is right. `TestRESTErrorBody/flag_on/not_member` (`rest_error_test.go` L89) asserts this exact value | holds |
| Step 8b asserts `.error.code` `PERMISSION_DENIED` | `scripts/chat-flow.sh` L238-L241. The group is created with B in `memberIds` (L222-L224), so B is a plain member. AddMember with role `MEMBER_ROLE_MEMBER`: `requireMembership` passes, and `allowed` is false for the member role (`chat_service.go` L586-L591), so the error wraps `domain.ErrForbidden`, which maps to `PERMISSION_DENIED` (`http.go` L50). `TestRESTErrorBody/flag_on/forbidden` (`rest_error_test.go` L90) | holds |
| Failure messages, `set -euo pipefail`, shellcheck | Both new checks are a bash conditional test comparing `$(field '.error.code')` with the expected string, followed by `\|\| fail "... got: <body>"`. A flag-off body gives `null`, and a non-JSON body makes jq fail inside the conditional of an `\|\|` list, where errexit does not apply. Either way the comparison is false and `fail` exits 1, printing the body, so the check fails closed. The EXIT trap still kills the port-forward. I ran `docker run --rm -v scripts:/mnt:ro koalaman/shellcheck:stable chat-flow.sh` (exit 0) and `bash -n scripts/chat-flow.sh` (exit 0) | holds |
| Live gate in a paid session (pre-merge vs live) | The spec puts the 5a/8b test, measurement 3 and DoD 5's flow log in dev, in a paid session (spec-44 L98, L107, L120). The PR body says they have not run yet ("Not yet run: `chat-flow.sh` against the deployed dev pod. That is the live gate, in a paid session after merge"), and it does not claim the flow log | holds (honest) |
| Revert = unset the flag (D5 a) | The overlay comment L7-L10 says "Revert: delete this patch (D5 a)". See N2: doing only that would leave 5a/8b red | holds, see N2 |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 5 (pre-merge part) | The flag is on in dev | `k8s/overlays/dev/kustomization.yaml` L11-L20, and the head render (rendered L128-L129) | yes |
| 5 (live part) | The live body's `error.code` is asserted, with a flow log in `docs/artifacts/evidence/` | The test-env item comes after the merge. No flow log in the diff, as expected. The PR body states this | not yet (live gate, expected) |
| D | Documents: none for T4. The flag-on shape is in `docs/adr/ADR-006.md` L288 (T2, at head) | ADR-006 L292 ("After the flag is on in dev and the in-repo client (`scripts/chat-flow.sh`) reads `error.code`") matches the diff. `docs/ERROR_CATALOGUE.md` already has `NOT_MEMBER` and `PERMISSION_DENIED` (`internal/errmap/http.go` L50-L51) | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | The diff touches only YAML and Bash, with no key comparisons |
| L2 A PR claim without a link to its source | yes (F1) | PR body, How Tested, fourth bullet: "`bash -n` and shellcheck pass on `chat-flow.sh` ... CI runs them on this head ([checks])". No workflow runs either one (`grep -n "shellcheck\|bash -n" .github/workflows/*.yaml Makefile` finds nothing), and the PR #132 check list (`gh pr checks 132`) has no shellcheck job. Every other claim was checked: each links its source or carries "(no link: reason)". `claims-check` 23/0 is confirmed in run 48471796276 ("claims-check: 23 claim(s), 0 failing"); `pin-check` runs in claims-check.yaml L37, `mktemp-check` in shared-scripts.yaml L37, and `script-test` is its own job. Line links at `32d35b2`: config.go#L82 (the `Envelope` field), chat_service.go#L586-L591 (the `allowed` check through `ErrForbidden`), rest_error_test.go#L64 (the `TestRESTErrorBody` doc comment), chatmgmt.yaml#L38-L39 (`containers:` / `- name: chatmgmt`) and ADR-006 `#15-error-response-format` (heading "#### 1.5 Error Response Format", L250) are all correct. rest_error.go#L18-L26 is off by one line (N1) |
| Public artifact (stage rule) | no | `scripts/public-artifact-check.sh pr-body.md`: clean (8 patterns), run with an empty deny file because the project's deny file was not given to this reviewer. A manual grep for wiki-link brackets, `/Users`, `/tmp`, "vault" and "Obsidian" found nothing |
| ADR amendment (stage rule) | no | The diff changes no ADR. The CI `adr-amendment` check passes |
| K1 Fail closed on missing/unexpected input | no | A missing `error` key gives `null`, and a non-JSON body makes jq fail. Both reach `fail` (`scripts/chat-flow.sh` L173-L174, L239-L240) |
| K2 make inherits MAKEFLAGS | no | The diff runs no make |
| K3 A failed step stops what follows | no | `fail` runs `exit 1` (`scripts/chat-flow.sh` L31). The assertion is an explicit `\|\| fail` and does not rely on errexit |
| K4 Check after the thing exists | no | Each assertion reads `/tmp/chat-response.json` right after the `req` that writes it (L167 then L173, L235-L237 then L239) |
| K5 `$()` in values passed to make | no | No make |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | Lens L2: the PR body says `bash -n` and shellcheck pass on `chat-flow.sh`, and its only source is the CI checks link ("CI runs them on this head"). CI runs neither. The claim is true (this review re-ran both, exit 0), but the linked source does not show it, and the claim carries no "(no link: reason)" | PR body, How Tested, fourth bullet. `grep -n "shellcheck\|bash -n" .github/workflows/*.yaml Makefile`: no match. `gh pr checks 132 --repo ae-lexs/realtime-messaging-platform`: 22 checks, none of them shellcheck | Fix in the PR description only, with no new commit. Split the bullet: "`bash -n` and shellcheck (koalaman/shellcheck:stable) pass on `chat-flow.sh` (no link: a local run, reproducible with the command; CI does not run shellcheck)", then the make targets with the checks link |
| N1 | nice-to-have | The `rest_error.go#L18-L26` link starts on a blank line (L18) and stops before the doc comment's last line. The comment is L19-L27, and the code that writes `error.code` is `envelopeFor`, L57-L67. The claim it supports is stated at L24-L25, inside the range, so the link still supports it | `internal/chatmgmt/port/rest_error.go` at `32d35b2` | Optional: link #L19-L27 or #L57-L67 when editing the body for F1 |
| N2 | nice-to-have | The overlay comment's revert, "delete this patch", and the PR's rollback ("delete the overlay patch and redeploy") would leave `chat-flow.sh` 5a/8b failing against the flag-off pod. A flag-only rollback that keeps the flow gate usable is a revert of `32d35b2`, or both halves together | `k8s/overlays/dev/kustomization.yaml` L9-L10; PR body, Rollout, last bullet; `scripts/chat-flow.sh` L173, L239 | Optional: say "revert the commit (both halves)", or note that the flow gate goes red until the script is reverted too |

## Raise the bar (not blocking)

- An offline check would give T4 a real red commit and guard against the patch drifting, for example a `script-test` fixture that renders `k8s/overlays/dev` and asserts that `CHATMGMT_REST_ERROR_ENVELOPE` is on `chatmgmt` only. The agent-merge policy wants a red commit on the PR (`stages/review.md`, Agent merge), and this PR has none, for the reason the spec gives.
- A pre-existing comment in `k8s/overlays/dev/kustomization.yaml` (L22-L24) says `scripts/deploy.sh` "runs `kustomize edit set image`". `scripts/deploy.sh` L87-L96 actually rewrites the image placeholders with `sed`. The PR does not touch that comment, but it is out of date.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings
- [ ] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: <check run link>

## Changelog

| Date | Change |
|---|---|
| 2026-12-10 | Review attempt 1 of PR #132 against #76. |
