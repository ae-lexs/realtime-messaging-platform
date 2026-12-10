---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#75
created: 2026-12-10
---

# Work item ae-lexs/realtime-messaging-platform#75: review against the ticket

**Spec source:** issue #75 (T3 of the #44 spec: section "### T3", Proposed solution row T3, measurement 4, DoD 4 and row D), with Alexis's 2026-12-08 ADR-review rule and 2026-12-09 decision option a. **Diff:** PR #130, `dc3144c...0d919fae8801bf57e0139d439871f8e2b4744d4a` (one commit).
**Reviewer:** fresh-context subagent, 2026-12-10, given spec, diff and PR body (also read: `docs/ERROR_CATALOGUE.md` and the touched files at head, `internal/` at head for the error each path returns, PR #130 check runs). **Attempt:** 1

**Verdict: FAIL.** Five important findings (F1-F5), no critical. F3, F4 and F5 can be fixed without a new commit (Alexis confirms on #75, or the PR body changes). F1 and F2 need a commit.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. #44 spec has all of them. T3 selects Proposed solution row T3, test `adr-amendment`, measurement 4, DoD 4 and row D |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. D1-D7 are cited. #75's scope change is decided (option a, [comment 7573986609](https://github.com/ae-lexs/realtime-messaging-platform/issues/75#issuecomment-7573986609)), and the ADR-review rule is [comment 7540103758](https://github.com/ae-lexs/realtime-messaging-platform/issues/75#issuecomment-7540103758) |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. DoD 4 names "the amended ADRs and RS-04; CI `adr-amendment`". Row D lists the T3 documents. Gap: row D lists the governing documents by name, and ADR-009 is not among them although it hand-writes codes too (see N1) |

**Grade:** usable with the gap above. Measurement 4 counts only `NOT_A_MEMBER|FORBIDDEN`. The ticket's "no contract-only name left outside amendment history" is broader than that, which is how F4 gets past the measurement.

## Diff stat

11 files, +132 / -65 (`diffstat.txt`).

| Area | Files | Inside the predicted set? |
|---|---|---|
| ADRs | `docs/adr/ADR-004.md`, `ADR-006.md`, `ADR-008.md`, `ADR-013.md`, `ADR-016.md` | Yes. ADR-006 was added by option a. ADR-005 and ADR-002 §4.1 were removed by option a. ADR-002 outside §4.1 has no hand-written codes at head (its only hits are L503-L514, inside §4.1, which runs L475-L515), so leaving it unedited is correct |
| Client contract | `docs/CLIENT_PROTOCOL_CONTRACT.md` (RS-04, and also EH-04) | Yes. EH-04 is beyond "RS-04", but it is the same kind of reference-only edit |
| Plan, feature doc | `docs/EXECUTION_PLAN.md` (L241, L251), `docs/features/chats-and-members.md` (L59) | Yes. L241 is an extra line beyond the predicted L251, same kind |
| Code comments, script label | `internal/chatmgmt/app/chat_service.go` (L329, L477), `chat_service_test.go` (L351), `scripts/chat-flow.sh` (step 8b) | Yes |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none (docs only) | Measurement 4 on the base `dc3144c`, re-run by this reviewer: `git grep -c -w -E 'NOT_A_MEMBER\|FORBIDDEN' dc3144c -- docs/adr docs/CLIENT_PROTOCOL_CONTRACT.md` gives ADR-004 1, ADR-006 20, ADR-008 2, ADR-013 1, ADR-016 3, CPC 1, which is 28 in scope. Out of scope: ADR-005 10, ADR-002 1. This matches the PR body | n/a. The trade-off is stated in the PR body (#44 spec, measurement 4) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| One dated, versioned amendment per document | ADR-004 v1.1, ADR-006 v1.6, ADR-008 v1.1, ADR-013 v1.2, ADR-016 v1.3, CPC 1.0.1. `scripts/adr-amendment-check.sh dc3144c 0d919fa` gives `passed (5 ADR(s))`. CI `adr-amendment` [pass](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48465996941/job/148878055132) | holds |
| Every renamed code is the catalogue's REST code for a row with the same HTTP status | I checked every live status/code pair in the ADR-006 and ADR-008 tables against `ERROR_CATALOGUE.md` (400 `INVALID_ARGUMENT`, `INVALID_OPERATION`, `CHAT_FULL`; 401 `INVALID_OTP`, `DEVICE_MISMATCH`, `INVALID_REFRESH_TOKEN`; 403 `NOT_MEMBER`, `PERMISSION_DENIED`; 404 `NOT_FOUND`; 409 `ALREADY_A_MEMBER`; 429 `RATE_LIMITED`). All match. The only exception is 422 `INVALID_SEQUENCE`, which is disclosed. The renames in ADR-004, -013, -016, CPC, the plan, the feature doc, the comments and `chat-flow.sh` match too. §10.4's key validation is `ErrInvalidInput` in code (`internal/domain/ids.go` L258, L262) | holds, except for one row choice (F3) |
| Reference only: no decision changes | No status or retry value changes. RS-04 and EH-04 Retry values match the catalogue (`no`, `no`, `yes`). Two problems: ADR-013's `FORBIDDEN` → `NOT_MEMBER` is a choice between two 403 rows (F3), and four replacements drop live decision text (F2) | does not fully hold |
| Every governing document in scope references the catalogue | Each amended document links `ERROR_CATALOGUE.md` | holds |
| No contract-only name left in scope outside amendment history (measurement 4, option a) | At head, `NOT_A_MEMBER\|FORBIDDEN` appears in `docs/adr` and CPC (ADR-005 and ADR-002 excluded) only inside `~~…~~` spans or Changelog rows. Measurement 4 = 0 | holds for measurement 4. It does not hold for the broader ticket wording in ADR-013 §4.2 (F4) |
| Every replaced line stays visible, struck through (R6, PR body) | Holds everywhere except ADR-004, where the struck line sits inside a mermaid fence and does not render as a strike (F1) | does not fully hold |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 4 | Every governing document references the catalogue | ADR-004 L668 (but inside the mermaid fence, F1), ADR-006 §1.6 L295, ADR-008 Changelog, ADR-013 L512/L1484-L1486, ADR-016 Changelog, CPC L78/L89. CI `adr-amendment` pass | Partly: F1, F4 |
| D | Documents: ADR-004, -006, -008, -013, -016 and CPC RS-04 (ADR-005 and ADR-002 §4.1 moved to #129); `EXECUTION_PLAN.md` L251; `features/chats-and-members.md` L59 | All present in the diff. Code agreement: `NOT_MEMBER`/`PERMISSION_DENIED` match `internal/errmap/http.go` L50-L51, and non-member paths return `ErrNotMember` (`internal/firestore/chat_tx.go` L549, L614, L676; `chat_service.go` L491) | Partly: F1, F2 |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | No key comparisons in the diff (comments only in Go) |
| L2 A PR claim without a link to its source | yes | PR body, What, ADR-006 bullet: "Published byte-identical from the source of record." (F5). Every other checkable claim links its source or carries a `(no link: reason)`. Its numbers match the diff: 28 in scope, the per-file counts, ADR-005 10, ADR-002 1, 5 ADRs. The anchors resolve (`#16-standard-error-codes`, `#5-reconnection-and-sync`, `#versioning`, `#changelog`, `#catalogue`) |
| Public artifacts (PR body) | no | `scripts/public-artifact-check.sh pr-body.md` gives clean; the operator re-ran it with the full deny list: `clean (1 input(s), 17 patterns)`. A manual read found no local paths, private note names or wiki-links. |
| ADR amendment R1-R6 | partly | R1-R5 hold in all five ADRs (new Changelog row with Reason, Evidence and Security change `no`; version above earlier ones; header `Amended` line; `(vX.Y` markers). R6 holds by text, but in ADR-004 the strike sits inside a code fence (F1), and in four places the live replacement is incomplete (F2) |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important | **ADR-004's amendment note is inside the mermaid code fence.** The `~~`…`~~ **(v1.1, amended…)** [error catalogue](…)` line sits at L668, between the diagram's last `style` line and the closing fence at L669 (the fence opens at L591). So the struck original and the catalogue link render as diagram source, not as a visible strike (R6) or a link. The line is not Mermaid syntax, so the §6 flowchart will most likely fail to parse on GitHub. This also contradicts the PR body's "Every replaced line stays visible, struck through" | `git show 0d919fa:docs/adr/ADR-004.md`, fences at L591 and L669, note at L668 | Back to execute: move the note below the closing fence (after L669) |
| F2 | important | **The replacement text drops in-force decision text, which survives only inside the strike.** By the R6 convention struck text is retired, so what remains is incomplete. All four instances: **(1)** ADR-006 L287, §1.5 step 1. The live text keeps only "The two 403s are … both send `code: 7`". It loses "Today, flag off (the default)", the body shape `{"code": <gRPC code number>, "message", "details": []}` and the status mapping. Step 2's "The same body **plus**…" now refers to struck text. **(2)** ADR-016 L739: "Member attempts add_member →" is gone from the live text, leaving "403 `PERMISSION_DENIED` (v1.3)". **(3)** ADR-016 L740: "Admin attempts role change →" is gone the same way. **(4)** ADR-016 L741: "Non-member attempts any operation →" is gone the same way | The diff hunks for ADR-006 @@ -282 and ADR-016 @@ -735 | Back to execute: restate each full line, with only the code changed, after the strike (as the table rows and §5.0 already do) |
| F3 | important | **ADR-013 `authorization_at_durability`: `FORBIDDEN` → `NOT_MEMBER` is a row choice, not the rename used everywhere else.** Everywhere else `FORBIDDEN` → `PERMISSION_DENIED`. Picking `ErrNotMember` instead is a new mapping choice between two 403 rows, which the 2026-12-08 rule says stops the item for Alexis. The evidence favours the choice: code returns `ErrNotMember` for non-members (`internal/firestore/chat_tx.go` L549, L614, L676; `chat_service.go` L491), and ADR-006 v1.0 §1.6 already reserved `NOT_A_MEMBER` for non-members. The amendment and the v1.2 Changelog disclose it. But the PR body's What bullet lists only `FORBIDDEN` → `PERMISSION_DENIED`, so it misstates the diff | ADR-013 L1450 (live), L1486 (note), L1564 (Changelog); PR body What, bullet 2 | Fix without a commit: Alexis confirms the row on #75 (decision table), and the PR body names this exception with a link to that confirmation. If Alexis declines, the line goes back to execute |
| F4 | important | **ADR-013 §4.2 keeps a hand-written code list with no disclosure.** ADR-013 is in scope. Its list `MESSAGE_TOO_LARGE`, `INVALID_ENCODING`, `INVALID_CONTENT_TYPE`, `INVALID_CONTENT` (table L805, L806, L807, L809) and the flowchart labels L827 (`MESSAGE_TOO_LARGE`) and L829 (`INVALID_ENCODING`) are untouched. Neither the PR body nor the v1.2 Changelog says so. Two of these codes have no catalogue row, and `MESSAGE_TOO_LARGE` is REST `INVALID_ARGUMENT` / WebSocket `message_too_large`. So mapping them is a decision, of the same kind #129 holds (the WebSocket frame codes, the 413 versus 400 question). This misses T3's "replacing their code lists … every row" and the ticket's "no contract-only name left outside amendment history". Measurement 4 passes only because it counts two names | `git show 0d919fa:docs/adr/ADR-013.md` L805-L809, L827, L829 | Fix without a commit: state in the PR body (and add to #129) that ADR-013 §4.2's content-validation codes are out of T3's reference-only scope and go to #129, with Alexis's confirmation |
| F5 | important (L2) | **One PR body claim has neither a link nor `(no link: reason)`.** "Published byte-identical from the source of record." (What, ADR-006 bullet). The source of record is private, so this needs the escape | `pr-body.md` line 5 | Fix without a commit: append `(no link: the source of record is private; the ADR's Published header line records v1.6, 2026-12-10)` or drop the sentence |

No critical findings.

**Nice-to-have (not blocking):**

| # | Finding | Evidence |
|---|---|---|
| N1 | ADR-009 is a governing document outside T3's list, and it still names `SERVICE_UNAVAILABLE`: in prose and diagrams at L309, L342, L551, L589, and in WebSocket error frames at L502 and L510, plus `INVALID_MESSAGE` at L496 (that part is #129's territory). After this PR, EH-04 (`ErrUnavailable`, citing "ADR-009 §Failure Classification") and ADR-013 (`UNAVAILABLE`) disagree with ADR-009. This is a spec gap: file a follow-up | `git grep -n -w SERVICE_UNAVAILABLE 0d919fa -- docs/adr/ADR-009.md` |
| N2 | `scripts/m1.4-flow.sh` L190's finding label says "the ADR-006 code NOT_A_MEMBER". ADR-006 v1.6 now says `NOT_MEMBER`. The grep accepts both, so behaviour is fine, but the label is stale. Not in T3's named set | `git show 0d919fa:scripts/m1.4-flow.sh` L190 |
| N3 | Consecutive amendment notes with no blank line between them merge into one paragraph when rendered: ADR-006 L2868-L2869 and ADR-013 L1484-L1486 | head files |
| N4 | ADR-006's v1.6 Changelog lists renames that appear nowhere in the live body: `BAD_REQUEST` → `INVALID_ARGUMENT`, `CONFLICT` → `ALREADY_EXISTS`, `INTERNAL_ERROR` → `INTERNAL`, `SERVICE_UNAVAILABLE` → `UNAVAILABLE`. They exist only in the struck §1.6 list, which is dropped, not mapped. `CONFLICT` → `ALREADY_EXISTS` in particular asserts a one-to-one mapping where 409 has three rows (`ALREADY_EXISTS`, `ALREADY_A_MEMBER`, `IDEMPOTENCY_KEY_REUSED`). Better to say these codes are replaced by the catalogue reference | ADR-006 L2914 |

## Raise the bar (not blocking)

- Extend measurement 4, for T3's successors, to every code name absent from the catalogue's REST code column, not only `NOT_A_MEMBER|FORBIDDEN`. That would have surfaced F4 mechanically.
- ADR-006 §2.1 (Request OTP) answers 429 `RATE_LIMITED` for "Too many OTP requests". The catalogue also has `PHONE_RATE_LIMITED` and `IP_RATE_LIMITED`, which may be what that path actually returns. This text predates the PR and was not checked against the code here.
- The CPC 1.0.1 link in the PR body points at §5 only. EH-04 is in §6 (`#6-error-handling`).

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (F1-F5 open)
- [ ] Every document in the definition of done updated and matching the code (F1, F2)
- [ ] Head still green after this commit: current head `0d919fa` is green ([checks](https://github.com/ae-lexs/realtime-messaging-platform/pull/130/checks)); re-check after `review.md` is committed

## Changelog

| Date | Change |
|---|---|
| 2026-12-10 | Review attempt 1 of PR #130 against #75. |
