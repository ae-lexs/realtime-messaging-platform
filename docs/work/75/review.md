---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#75
created: 2026-12-10
---

# Work item 75: review against the ticket

<!--
Review template v0.3 (v0.3: every instance of each kind of finding in one pass, #125). Lives at docs/work/75/review.md and is committed to the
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

**Spec source:** issue #75 / #44 spec T3 (section "### T3", Proposed solution row T3, measurement 4, DoD 4, row D), with Alexis's ADR-review rule ([comment 7540103758](https://github.com/ae-lexs/realtime-messaging-platform/issues/75#issuecomment-7540103758)), scope option a ([comment 7573986609](https://github.com/ae-lexs/realtime-messaging-platform/issues/75#issuecomment-7573986609)) and the attempt-2 decisions on F3/F4 ([comment 7574539134](https://github.com/ae-lexs/realtime-messaging-platform/issues/75#issuecomment-7574539134)). **Diff:** PR #130, `dc3144c...fc21bc893dde5ded8da52c98bf4aa0da96a2997c` (three commits: `0d919fa` amendments, `0d5c7f7` attempt-1 review, `fc21bc8` attempt-2 fixes).
**Reviewer:** fresh-context subagent, 2026-12-10, context given: spec, diff, PR body, attempt-1 review, decisions on #75, head files read-only (also read: `docs/ERROR_CATALOGUE.md`, `internal/errmap/catalogue_test.go`, the touched ADRs and CPC at head, PR #130 check runs via `gh pr checks 130`, the linked issue comments via `gh api`). **Attempt:** 2

**Verdict: PASS.** No critical or important findings. F1 and F2 are fixed in `fc21bc8` without new damage; F3 is covered by Alexis's decision and the catalogue has the `NOT_MEMBER` row; F4 and F5 are disclosed in the PR body with links. Six nice-to-haves (N1-N6) below, none blocking.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. The #44 spec has all of them (`spec-44.md`); T3 selects Proposed solution row T3 (L54), test `adr-amendment`, measurement 4 (L108), DoD 4 (L119) and row D (L122) |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. D1-D7 cited on #75's body; scope option a (7573986609), the ADR-review rule (7540103758), and F3 (keep `NOT_MEMBER`, conditional on a catalogue row) and F4 (out of scope, to #129) answered in 7574539134. Nothing open on #75 |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. DoD 4 names "the amended ADRs and RS-04; CI `adr-amendment`"; row D names the T3 documents. Known gap (attempt-1 N1, now moved to #129): ADR-009 is not in row D |

**Grade:** usable as is, with ADR-005, ADR-002 §4.1, ADR-013 §4.2 and ADR-009 carved out by recorded decisions to [#129](https://github.com/ae-lexs/realtime-messaging-platform/issues/129).

## Diff stat

12 files, +239 / -65 (`diffstat.txt`). Attempt 2 (`fc21bc8`) touches only ADR-004, ADR-006 and ADR-016 (`diff-attempt2.patch`).

| Area | Files | Inside the predicted set? |
|---|---|---|
| ADRs | `docs/adr/ADR-004.md`, `ADR-006.md`, `ADR-008.md`, `ADR-013.md`, `ADR-016.md` | yes (ADR-005 and ADR-002 §4.1 removed by option a; ADR-002 outside §4.1 has no hand-written code: its only base hit is in §4.1, `git grep -c ... dc3144c` gives ADR-002 1) |
| Client contract | `docs/CLIENT_PROTOCOL_CONTRACT.md` (RS-04; also EH-04) | yes (EH-04 is the same kind of reference-only edit) |
| Plan, feature doc | `docs/EXECUTION_PLAN.md` (L241, L251), `docs/features/chats-and-members.md` (L59) | yes |
| Code comments, script label | `internal/chatmgmt/app/chat_service.go` (L329, L477), `chat_service_test.go` (L351), `scripts/chat-flow.sh` (step 8b, the only old-name label in that script) | yes |
| Work artifact | `docs/work/75/review.md` (attempt-1 review, `0d5c7f7`) | yes (review stage output) |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| none (docs only) | Measurement 4 on base `dc3144c`, re-run here: `git grep -c -w -E 'NOT_A_MEMBER\|FORBIDDEN' dc3144c -- docs/adr docs/CLIENT_PROTOCOL_CONTRACT.md` gives CPC 1, ADR-004 1, ADR-006 20, ADR-008 2, ADR-013 1, ADR-016 3 (28 in scope); ADR-005 10, ADR-002 1 out of scope. Matches the PR body | n/a; the trade-off is stated in the PR body with a link to #44 measurement 4 |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| **F1 fixed:** ADR-004's amendment note outside the §6 mermaid fence | At head the fence opens at ADR-004 L591 and closes at L667; the struck note is L669, the live `REJECT["Reject: NOT_MEMBER"]` is L612 inside the fence. `fc21bc8` only moves the closing fence above the note (`diff-attempt2.patch`) | holds |
| **F2 fixed:** ADR-006 §1.5 step 1 and ADR-016's three test conditions keep their live text | ADR-006 L287: a word diff of struck vs live text shows only the code names replaced and a catalogue reference added; "Today, flag off (the default)", the body shape and the status mapping are live again, so step 2's "The same body **plus**" has its referent. ADR-016 L739-L741: struck and live text are identical after the code rename | holds |
| **F3:** ADR-013 `authorization_at_durability` `FORBIDDEN` → `NOT_MEMBER` covered by decision, catalogue has the row | Decision: [7574539134](https://github.com/ae-lexs/realtime-messaging-platform/issues/75#issuecomment-7574539134), row F3. Catalogue at head: `ErrNotMember` \| `PERMISSION_DENIED` \| 403 \| `NOT_MEMBER` (`docs/ERROR_CATALOGUE.md`, Catalogue table). ADR-013 L1451 (live), L1486 (note), L1564 (Changelog names the exception). The PR body's What bullet 2 names the exception with links | holds |
| **F4:** ADR-013 §4.2 codes and ADR-009 `SERVICE_UNAVAILABLE` disclosed as out of scope with links | PR body Trade-offs bullet 6 links the decision (7574539134) and the [#129 comment](https://github.com/ae-lexs/realtime-messaging-platform/issues/129#issuecomment-7574506622), which lists every code and line. `git diff dc3144c fc21bc8 -- docs/adr/ADR-013.md docs/adr/ADR-009.md` touches none of `MESSAGE_TOO_LARGE`/`INVALID_ENCODING`/... (count 0): left unchanged as decided | holds (see N1) |
| **F5:** PR-body claim escape | PR body What bullet 1: "Published byte-identical ... (no link: the source of record is private)"; ADR-006 L6 says `Published: v1.6, 2026-12-10` | holds |
| One dated, versioned amendment per document | ADR-004 v1.1, ADR-006 v1.6, ADR-008 v1.1, ADR-013 v1.2, ADR-016 v1.3, CPC 1.0.1 (Versioning row L175). `scripts/adr-amendment-check.sh dc3144c fc21bc893dde5ded8da52c98bf4aa0da96a2997c` from the worktree: `ok` for all five, `passed (5 ADR(s))`, exit 0 | holds |
| Every renamed code is the catalogue's REST code for a row with the same HTTP status | Checked every live pair at head against the catalogue: 400 `INVALID_ARGUMENT` (ADR-006 L322-L328, L480, L612, L979, L1557, L2060, C.1 L2683), 401 `UNAUTHENTICATED` (L202; ADR-013 L1420), 403 `NOT_MEMBER` (ADR-006 L1136, L1193, L1433, L1441, L1559, L1599, L2102, L2104, L2793, L2848; ADR-004 L612; ADR-008 L1000, L1040; ADR-013 L1451; ADR-016 L741; plan L241, L251; feature doc L59; Go comments), 403 `PERMISSION_DENIED` (ADR-006 L1191, L1251, L1286, L2104, C.2 L2718; ADR-016 L739-L740; feature doc L59; `chat-flow.sh` 8b), 404 `NOT_FOUND` (L981, L1253), 503 `UNAVAILABLE` (ADR-013 L508, L1410). A scan of every live `\| <status> \| \`CODE\`` table row and every `"code": "..."` example outside strikes and Changelogs finds only codes in the catalogue's REST column, plus the disclosed 413 `PAYLOAD_TOO_LARGE`, 422 `UNPROCESSABLE_ENTITY` and ADR-008's 422 `INVALID_SEQUENCE` (and field-level `TOO_LONG`, `REQUIRED`, `MIN_LENGTH`, which are `field_errors` codes, not error codes) | holds |
| Reference only: no status, retry or decision change | No HTTP status changes (above). CPC RS-04 Retry `no` = catalogue `ErrForbidden`/`ErrNotMember` `no`; EH-04 Retry `yes` = `ErrUnavailable` `yes`. The one row choice (F3) is decided by Alexis. ADR-013 `revocation_fail_secure` keeps 503 while code returns 401: a pre-existing ADR/code disagreement, not introduced here, filed as [#131](https://github.com/ae-lexs/realtime-messaging-platform/issues/131) and disclosed in the PR body | holds |
| No struck line whose live replacement drops text; no amendment text inside a code fence (whole diff) | Script over every changed doc at head: every struck table row (ADR-006 19 pairs, ADR-008 2, CPC 2) and inline strike (ADR-006 L287, L1433, L1439/L1441, L2060; ADR-016 L739-L741) compared after code rename: all identical or differ only by an added catalogue reference (ADR-006 L287, L1433, L1441, L2060; CPC L78, L89). Every added line inside a fence (ADR-004 L612; ADR-006 L202, L2683, L2718, L2793, L2848; ADR-013 L508, L1410, L1420, L1451) is the bare code change, with its struck original in a note after the closing fence (ADR-004 L669; ADR-006 L211, L2704, L2729, L2868-L2869; ADR-013 L512, L1484-L1486). No `~~`, `(v1.x`, `(1.0.1)` or catalogue link inside any fence | holds: no instance found |
| Measurement 4: 0 outside ADR-005/ADR-002, struck spans and Changelog/Versioning | `git grep -n -w -E 'NOT_A_MEMBER\|FORBIDDEN' fc21bc8 -- docs/adr docs/CLIENT_PROTOCOL_CONTRACT.md`, ADR-005/ADR-002 excluded, `~~…~~` removed: 7 lines left, all Changelog rows (ADR-004 L1659, ADR-006 L2914, L2916, L2917, ADR-008 L1047, ADR-013 L1564, ADR-016 L871). In-scope count = 0 | holds |
| Every governing document in scope references the catalogue | Each amended document links `ERROR_CATALOGUE.md` in its body: ADR-004 L669, ADR-006 L295, ADR-008 Changelog L1047 (no body link; see N5), ADR-013 L512, L1484-L1486, ADR-016 Changelog L871 (no body link; see N5), CPC L78, L89 | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 4 | Every governing document references the catalogue; CI `adr-amendment` green | Claims table above; `adr-amendment` pass on head `fc21bc8` ([job](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48468796702/job/148887472957)) | yes |
| D | Documents: ADR-004, -006, -008, -013, -016 and CPC RS-04 (ADR-005 and ADR-002 §4.1 moved to #129 by option a); `EXECUTION_PLAN.md` L251; `features/chats-and-members.md` L59 | All in the diff. Match the code: `NOT_MEMBER`/`PERMISSION_DENIED` are the REST codes of `ErrNotMember`/`ErrForbidden` in the catalogue, which `TestErrorCatalogueMatchesErrmap` (`internal/errmap/catalogue_test.go` L95) holds to `internal/errmap`; non-member paths return `ErrNotMember` (`chat_service.go` `requireMembership`, comment L477; test L351 `require.ErrorIs(t, err, domain.ErrNotMember)`). ADR-006 v1.6 is stated published byte-identical from a private source of record (ADR-006 L6; not verifiable here) | yes |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | The only Go changes are comments (`chat_service.go` L329, L477; `chat_service_test.go` L351) |
| L2 A PR claim without a link to its source | no | Every checkable claim in `pr-body.md` links its source or carries `(no link: reason)` (What bullet 1; How Tested bullets 1-2). Links resolve at `fc21bc8`: anchors `#catalogue`, `#16-standard-error-codes`, `#changelog` (all five ADRs have `## Changelog`), `#L6` (the `Published` line), `#5-reconnection-and-sync`, `#versioning` exist; SHAs `0d919fae…`, `dc3144c3…`, `0d5c7f7` resolve, and `0d5c7f7:docs/work/75/review.md` exists; issue comments 7574506622 (#129), 7258068180 and 7430114087 (#44), 7540103758, 7573986609, 7574539134 (#75) exist (`gh api .../issues/comments/<id>`); #129 and #131 are open. The live PR body equals `pr-body.md` (`gh pr view 130 --json body`, only a trailing newline differs). Wording nits: N2, N4 |
| Public artifacts (PR body) | no | `public-artifact-check.sh pr-body.md` with an empty deny file: `clean (1 input(s), 8 patterns)`; the full private deny list was not available to this reviewer. The operator re-ran it with the full deny list on the live PR body and the attempt-2 tracker comments (#75, #129 x2, #131's body): `clean (5 input(s), 17 patterns)`. A manual grep for local paths, wiki-link brackets, vault and private note names found none |
| ADR amendment R1-R6 | no | R1-R5: each ADR has a new Changelog row with **Reason:**, **Evidence:**, **Security change:** `no`, a version above earlier rows, the version in its `Amended` header line, and `(vX.Y` markers in the body; the script passes. R6: every replaced line is struck and visible outside code fences (claims table); ADR-006 §1.6's v1.0 list is kept struck (L301-L314) under the reference paragraph (L295) |

## Findings

No critical or important findings.

**Nice-to-have (not blocking):**

| # | Finding | Evidence |
|---|---|---|
| N1 | ADR-013's v1.2 Changelog row does not say that §4.2's content-validation codes are left unchanged and out of scope. The F4 decision table's "What changes if yes" column anticipated "the PR body and ADR-013's Changelog row name them as out of scope"; the recorded decision (7574539134) requires only "left unchanged here and added to #129", which holds, and the PR body discloses it. A reader of ADR-013 alone sees §4.2's hand-written codes with no pointer to #129 | ADR-013 L1564; ADR-013 §4.2 unchanged; [decision table](https://github.com/ae-lexs/realtime-messaging-platform/issues/75#issuecomment-7574370038) row F4 |
| N2 | PR body What bullet 5 says every replacement "restates the full line with only the code changed". It overgeneralizes: ADR-006 §1.6's 14 rows are replaced by a reference paragraph (L295; the bullet 2 text says so); fenced lines are edited in place with the struck original in a note after the fence (ADR-004 L612/L669; ADR-006 L202/L211, L2683/L2704, L2718/L2729, L2793+L2848/L2868-L2869; ADR-013 L508/L512, L1410+L1420+L1451/L1484-L1486); and six replacements add a catalogue reference besides the rename (ADR-006 L287, L1433, L1441, L2060; CPC L78, L89). No text is lost; only the description is loose | `pr-body.md` What bullet 5 |
| N3 | Carried from attempt 1 N3: consecutive amendment notes with no blank line between them render as one paragraph | ADR-006 L2868-L2869; ADR-013 L1484-L1486 |
| N4 | Carried from attempt 1 N4: ADR-006's v1.6 Changelog lists renames that exist only in the struck §1.6 list (`BAD_REQUEST` → `INVALID_ARGUMENT`, `CONFLICT` → `ALREADY_EXISTS`, `INTERNAL_ERROR` → `INTERNAL`, `SERVICE_UNAVAILABLE` → `UNAVAILABLE`); `CONFLICT` → `ALREADY_EXISTS` implies one-to-one where 409 has three catalogue rows. Also the PR body's CPC 1.0.1 link points at §5 only, while EH-04 is in §6 (`#6-error-handling`, CPC L81) | ADR-006 L2914; `pr-body.md` What bullet 3 |
| N5 | ADR-008 and ADR-016 link the catalogue only by path in their Changelog rows, not in the body next to the amended text, unlike ADR-004, -006, -013 and CPC | ADR-008 L1000, L1040, L1047; ADR-016 L739-L741, L871 |
| N6 | Carried from attempt 1 N2: `scripts/m1.4-flow.sh` L190's finding label still says "the ADR-006 code NOT_A_MEMBER" (the grep accepts both names); outside T3's named set | `git grep -n NOT_A_MEMBER fc21bc8 -- scripts` |

## Raise the bar (not blocking)

- Measurement 4 counts only `NOT_A_MEMBER|FORBIDDEN`; for T3's successors and #129, extend it to every code absent from the catalogue's REST column (the table/example scan used in this review is a few lines of script).
- `internal/chatmgmt/app/chat_service.go` contains mojibake (`Â§`, `â`) in 29 lines at base and head (`grep -c $'\xc3\x82'`); the PR did not introduce it, but L477's edited line carries it forward.
- ADR-006 §2.1 answers 429 `RATE_LIMITED` for "Too many OTP requests", while the catalogue also has `PHONE_RATE_LIMITED` and `IP_RATE_LIMITED`; not checked against the code here (attempt-1 raise-the-bar, still open).

## Gate

- [ ] `review.md` committed on the PR head (the branch carries attempt 1 at `docs/work/75/review.md`; this attempt-2 result is not committed yet)
- [ ] No open critical or important findings (none found in this attempt)
- [ ] Every document in the definition of done updated and matching the code (all row D documents updated; see DoD table)
- [ ] Head still green after this commit: head `fc21bc8` has 22/22 checks passing (`gh pr checks 130`, e.g. [adr-amendment](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48468796702/job/148887472957), [claims-check](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48468796730/job/148887473030), [Unit Tests](https://github.com/ae-lexs/realtime-messaging-platform/actions/runs/48468796639/job/148887473366)); re-check after this `review.md` is committed

## Changelog

| Date | Change |
|---|---|
| 2026-12-10 | Review attempt 2 of PR #130 against #75. |
