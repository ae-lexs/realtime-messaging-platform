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

**Spec source:** issue #76 / #44 spec T4 (section "T4", Proposed solution row T4, Test plan row `chat-flow.sh` 5a/8b, measurement 3, DoD 5, D4-D7). **Diff:** PR #132, `7ec780a...116f5a8e469736d3293c53595c4e2aa45819e1d5` (code commit `32d35b2`, plus `116f5a8` adding `docs/work/76/review.md`, attempt 1).
**Reviewer:** fresh-context subagent, 2026-12-10, context given: spec, diff, PR body, attempt-1 review, red/green logs, head files read-only. **Attempt:** 2
**Verdict: PASS.**

No critical or important findings. Attempt 1's F1 (lens L2) is fixed in the PR body. N1 (the line range) is fixed. N2 is fixed in the PR body, though the overlay comment still gives the narrower revert (N1 below, nice-to-have). The code, config and assertions are correct, and the PR body is honest that the live gate has not run.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes, across the two sources. Issue #76 has Problem, Decision, Change and Done when. The #44 spec's T4 section (spec-44 L150-L154) picks the Proposed solution row T4 (L55), Test plan row `chat-flow.sh` 5a/8b (L98), measurement 3 (L107) and DoD 5 (L120). Context is #44's. |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. Every row of issue #76's Decision table is "cited" (D7 a, the order, D5 a, D1 c, D2 b, D3 a, D4 a, D6). The spec gate passed 2026-12-05 (spec-44 L12). |
| Definition of done: each item tagged and naming an artifact; Documents row present | DoD 5 is tagged "test env" and names `k8s/overlays/dev` and a `docs/artifacts/evidence/` flow log (spec-44 L120). Row D (L122) lists no T4 document. The flag-on shape is T2's ADR-006 §1.5 text, already at head (`docs/adr/ADR-006.md` L288). |

**Grade:** usable as is.

## Diff stat

`git diff --stat 7ec780a...HEAD` in the head worktree: 3 files, +145 / -2.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Kubernetes dev overlay | `k8s/overlays/dev/kustomization.yaml` (+15) | yes (row T4: "`CHATMGMT_REST_ERROR_ENVELOPE=true` in `k8s/overlays/dev`") |
| In-repo client | `scripts/chat-flow.sh` (+11 / -2) | yes (row T4: "`chat-flow.sh` steps 5a and 8b assert `.error.code`") |
| Work record | `docs/work/76/review.md` (+119, commit `116f5a8`) | yes. This is the factory's review artifact for attempt 1, required on the PR head (`stages/review.md`), not a code change |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none. The red state is the base `7ec780a` | `red-execute-1.log`: the dev overlay rendered on `7ec780a` has no `CHATMGMT_REST_ERROR_ENVELOPE` (grep exit 1, 366 lines, 4 Deployments). `green-execute-1.log`: the render diff is only `127a128,129` (the env entry), and the flag is on `chatmgmt` only. I re-ran the head render: 368 lines, which is the base plus 2. `jq -r .error.code` gives `null` on a flag-off fixture body (re-run: `NOT_MEMBER` / `null`), so the new assertion fails against a flag-off pod | n/a. One code commit, `32d35b2`. This is consistent with the spec: T4's only test is the live gate (spec-44 L98, L154), and no offline test exists that could fail first. The PR body says so (Trade-offs, first bullet) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| `CHATMGMT_REST_ERROR_ENVELOPE=true` in the dev overlay | `k8s/overlays/dev/kustomization.yaml` L11-L20: a JSON 6902 patch targeting `kind: Deployment, name: chatmgmt`, `op: add` at `/spec/template/spec/containers/0/env/-`, value a string `"true"`. I re-rendered it with `docker compose run --rm -T toolbox kubectl kustomize k8s/overlays/dev` (exit 0). Rendered L128-L129 hold the entry, inside the Deployment `chatmgmt` (rendered L93; the next Deployment, `fanout`, starts at L171). The output has 4 Deployments, and the variable appears once | holds |
| Lands on the chatmgmt container only | `k8s/base/chatmgmt.yaml` L38-L39: `containers:` then `- name: chatmgmt`, the only container, with no initContainers, so `containers/0` is it. The base already has an `env` list (L46), so `env/-` appends to it and does not fail. `fanout`, `gateway` and `ingest` have no new entry in the render | holds |
| The value reaches the config key the handler reads | `internal/config/config.go` L206-L208: the env provider lower-cases the name and maps `_` to `.`, so the variable becomes `chatmgmt.rest.error.envelope`, which binds to `ChatMgmtConfig.REST.Error.Envelope` (L67, L74, L82). `cmd/chatmgmt/main.go` L193 passes it to `port.ServeMuxOptions`, and `internal/chatmgmt/port/rest_options.go` L17 passes it to `restErrorHandler` | holds |
| The base stays off | `grep -rn REST_ERROR k8s/` finds only `k8s/overlays/dev/kustomization.yaml:19`. A Go bool defaults to false (config.go L79-L81 comment, "Off by default") | holds |
| `scripts/deploy.sh` render unaffected | `scripts/deploy.sh` L86-L95 pipes `kubectl kustomize k8s/overlays/dev` through `sed` placeholder substitutions into `kubectl apply -f -`. The new entry holds no placeholder string, so no `sed` expression touches it | holds |
| Step 5a asserts `.error.code` `NOT_MEMBER` | `scripts/chat-flow.sh` L173-L175. Trace at head: GET `/v1/chats/{id}` as C goes in-process (`cmd/chatmgmt/main.go` L203, `RegisterChatMgmtServiceHandlerServer`), then `ChatHandler.GetChat` returns `errmap.ToGRPCError(ctx, err)` (`internal/chatmgmt/port/chat_handler.go` L98, L103). `ChatService.GetChat` calls `requireMembership` (`internal/chatmgmt/app/chat_service.go` L345), and a missing membership wraps `domain.ErrNotMember` (L490-L491). `ToGRPCError` keeps the domain error through `domainStatusError.Unwrap` (`internal/errmap/grpc.go` L142-L159). `envelopeFor` takes `errmap.ToHTTPError`'s code (`internal/chatmgmt/port/rest_error.go` L57-L67), which is `NOT_MEMBER` (`internal/errmap/http.go` L51). `ErrNotMember` and `ErrForbidden` are separate sentinels (`internal/domain/errors.go` L18-L19). `restError.Code` is tagged `json:"code"` (rest_error.go L47) and `Marshal` writes it under `error` (L95), so `.error.code` is the right path. `TestRESTErrorBody` flag_on, "not member" (`rest_error_test.go` L89) asserts this value | holds |
| Step 8b asserts `.error.code` `PERMISSION_DENIED` | `scripts/chat-flow.sh` L238-L241. Step 8 creates the group with B in `memberIds` (L221-L222), so B is a plain member. AddMember as B with role member: `requireMembership` passes (`chat_service.go` L580), `allowed` is false for the member role (L586), and the error wraps `domain.ErrForbidden` (L590-L591), which maps to `PERMISSION_DENIED` (`http.go` L50). The handler maps it with `ToGRPCError` (`chat_handler.go` L173-L192). `rest_error_test.go` L90 asserts it | holds |
| Fails closed, shellcheck | Each new check is a bash conditional test comparing `$(field '.error.code')` with the expected string, followed by `\|\| fail "..."`, and `field` is `jq -r "$1" /tmp/chat-response.json` (L71). A flag-off body gives `null` (re-run), and a non-JSON body makes jq exit 5 (re-run) inside the left side of an `\|\|` list, where errexit is off. Either way the comparison is false and `fail` exits 1 with the body (L31). `docker run --rm -v scripts:/mnt:ro -w /mnt koalaman/shellcheck:stable chat-flow.sh`: exit 0. `bash -n scripts/chat-flow.sh`: exit 0 | holds |
| Live gate in a paid session (pre-merge vs live) | The spec puts the 5a/8b test, measurement 3 and DoD 5's flow log in dev, in a paid session (spec-44 L98, L107, L120). The PR body says "Not yet run: `chat-flow.sh` against the deployed dev pod. That is the live gate, in a paid session after merge", and its Rollout section describes DoD 5 and measurement 3 as targets, not results. The diff has no flow log and the body does not claim one | holds (honest) |
| Revert = unset the flag (row T4, D5 a) | The overlay comment L9-L10 says "Revert: delete this patch (D5 a)", which matches row T4's wording. The PR body's rollback now says to revert the whole PR, because removing only the patch leaves 5a/8b red (attempt 1 N2). See N1 for the comment | holds, see N1 |

## Attempt 1 findings, re-checked

| Attempt 1 | Now | Evidence |
|---|---|---|
| F1 (important, L2): `bash -n` and shellcheck were credited to CI | resolved | PR body, How Tested, fourth bullet: "(no link: a local run, reproducible with the command; CI does not run shellcheck or `bash -n`)". That is true: `grep -n "shellcheck\|bash -n" .github/workflows/*.yaml` finds nothing. The make targets are now a separate bullet with the checks link. The live body (`gh pr view 132 --json body`) matches the `pr-body.md` input, apart from the trailing newline |
| N1 (nice-to-have): `rest_error.go#L18-L26` started on a blank line | resolved | The link is now `#L19-L27`. At `32d35b2`, L19 is `// restErrorHandler writes REST error bodies` and L27 ends the doc comment |
| N2 (nice-to-have): a rollback that deleted only the patch left 5a/8b red | resolved in the PR body. The code comment is unchanged (N1 below) | PR body, Rollout, last bullet: "revert this PR and redeploy: deleting only the overlay patch would leave `chat-flow.sh` steps 5a and 8b asserting an `error.code` the pod no longer sends" |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 5 (pre-merge part) | The flag is on in dev | `k8s/overlays/dev/kustomization.yaml` L11-L20, and the head render (rendered L128-L129) | yes |
| 5 (live part) | The live body's `error.code` is asserted, with a flow log in `docs/artifacts/evidence/` | This test-env item comes after the merge. There is no flow log in the diff, as expected, and the PR body says it has not run | not yet (live gate, expected) |
| D | Documents: none for T4 (spec-44 L122) | `docs/adr/ADR-006.md` L288 already describes the flag-on body with `NOT_MEMBER` and code 7, matching what 5a asserts. `docs/ERROR_CATALOGUE.md` holds the names from `internal/errmap/http.go` L50-L51 | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | The diff touches only YAML, Bash and a Markdown work record. No key comparisons |
| L2 A PR claim without a link to its source | no | I checked every checkable claim in the PR body. Each one links its source or carries "(no link: reason)". Line links at `32d35b2`, read from the files: `config.go#L82` (the `Envelope` field, "Off by default" in L79-L81); `rest_error.go#L19-L27` (the doc comment saying the flag-on body takes `errmap.ToHTTPError`'s code); `chat_service.go#L586-L591` (`allowed`, then the deny error wrapping `domain.ErrForbidden`); `rest_error_test.go#L64` (`// TestRESTErrorBody ...`); `chatmgmt.yaml#L38-L39` (`containers:` / `- name: chatmgmt`); ADR-006 `#15-error-response-format` (heading "#### 1.5 Error Response Format", L250). The "CI runs X" claims are claims-check (`claims-check.yaml` L31), pin-check (L37), mktemp-check (`shared-scripts.yaml` L37) and script-test (`script-test.yaml` L28). All four ran green on `32d35b2`: runs 48471796276, 48471796187 and 48471796207. The claims-check log says "claims-check: 23 claim(s), 0 failing" (run 48472727464 on `116f5a8` says the same). The one bare reference is "review N2" in the Rollback bullet, which sits beside a #76 link (N2 below) |
| Public artifact (stage rule) | no | `PUBLIC_ARTIFACT_DENY_FILE=<empty file> scripts/public-artifact-check.sh pr-body.md docs/work/76/review.md` (the factory's script): "clean (2 input(s), 8 patterns)". The empty deny file is used because the project's deny file was not given to this reviewer; the operator re-ran it with the full deny list on the live PR body and this file: clean (17 patterns). A grep of `pr-body.md` for wiki-link brackets, local and temp paths, and private note names finds nothing |
| ADR amendment (stage rule) | no | The diff changes no ADR. The CI `adr-amendment` check passes on both commits |
| K1 Fail closed on missing/unexpected input | no | A missing `error` key gives `null`, and a non-JSON body makes jq exit 5. Both reach `fail` (`scripts/chat-flow.sh` L173-L174, L239-L240) |
| K2 make inherits MAKEFLAGS | no | The diff runs no make |
| K3 A failed step stops what follows | no | Each assertion is an explicit `\|\| fail` (`fail` runs `exit 1`, L31) and does not rely on errexit |
| K4 Check after the thing exists | no | Each assertion reads `/tmp/chat-response.json` right after the `req` that writes it (L167 then L173; L235-L236 then L239) |
| K5 `$()` in values passed to make | no | No make |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | The overlay comment still gives the narrower revert, "Revert: delete this patch (D5 a)". The PR body's rollback now says that doing only that leaves `chat-flow.sh` 5a/8b red against the flag-off pod. The comment follows row T4's wording ("revert = unset it", spec-44 L55), so it isn't wrong, but a reader of the file alone misses the coupling. Attempt 1 N2, code half | `k8s/overlays/dev/kustomization.yaml` L9-L10 at `32d35b2`; PR body, Rollout, last bullet | Optional, in a later change: add "and revert `chat-flow.sh` 5a/8b, or the flow gate goes red" |
| N2 | nice-to-have | The Rollback bullet cites "review N2" as plain text. The claim also links #76, which does not itself discuss the coupling | PR body, Rollout, last bullet | Optional: link `docs/work/76/review.md` at `116f5a8` |

No critical or important findings.

## Raise the bar (not blocking)

- An offline check would give T4 a real red commit and stop the patch drifting: for example, a `script-test` fixture that renders `k8s/overlays/dev` and asserts that `CHATMGMT_REST_ERROR_ENVELOPE` is on `chatmgmt` only. This is carried from attempt 1.
- A pre-existing comment in `k8s/overlays/dev/kustomization.yaml` (L22-L24) says `scripts/deploy.sh` "runs `kustomize edit set image`". `scripts/deploy.sh` L86-L95 actually rewrites the placeholders with `sed`. This is carried from attempt 1 and is outside this diff.
- When this review ran, some checks on head `116f5a8` were still pending: script-test, Unit Tests, Go Lint, Docker Build x4, govulncheck, branch-name-check and pr-title-check (`gh pr checks 132`). Every check on code commit `32d35b2` is a success. `116f5a8` adds only a Markdown file, so the Gate's "head still green" item is open until those finish.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings
- [ ] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: <check run link>

## Changelog

| Date | Change |
|---|---|
| 2026-12-10 | Review attempt 2 of PR #132 against #76 (re-check after a PR-body fix). |
