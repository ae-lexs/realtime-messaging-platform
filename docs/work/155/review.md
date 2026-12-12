---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#155
created: 2026-12-12
---

# Work item 155: review against the ticket

**Spec source:** `docs/work/155/spec.md` (spec `schema_version: 1`). **Diff:** PR #156, `main...a7ee6e1` (base `21870ac`).
**Reviewer:** fresh-context Claude subagent, 2026-12-12. Context given: the spec, the diff (excluding `docs/work/`) and the PR body; read-only worktree of `a7ee6e1`; `21870ac:CLAUDE.md`; review attempt 1 (`a4cc66a:docs/work/155/review.md`); the review stage contract, review lenses, K1-K5 and the template. It ran the fixture suite and the check (host macOS, and in the `rmp-wt-155-toolbox` image with GNU grep 3.8 / bash 5.2), wrote its own fixtures under its scratch `exp/` folder, rendered them with `gh api -X POST /markdown` (gfm), and ran `adr-amendment-check.sh` and `public-artifact-check.sh`. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. The first evidence row ("See context.md E1-E5") has empty columns (carried from attempt 1, nice-to-have) |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes, three rows cited |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes (1-3, D) |

**Grade:** usable as is. Gap noted, not a send-back: the spec scopes the check to Markdown links and bytes; it does not name Claude Code's own `@path` import, which is the one pointer shape that loads a document into every session (F1).

## Diff stat

`git diff --stat 21870ac a7ee6e1`: 52 files, +556 / -70.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Entry point | `CLAUDE.md` (66 lines to 17; 3,216 B to 1,524 B) | yes |
| Check | `scripts/claude-md-check.sh` (129 lines), `scripts/tests/claude-md-check.test.sh` (112 lines), 22 fixture folders under `scripts/tests/fixtures/claude-md-check/` | yes |
| Wiring | `Makefile` (+target, `ci-local`, `ci-fast`, `script-test`), `.github/workflows/claims-check.yaml` (+2 steps) | yes |
| Docs | `CONTRIBUTING.md` (+8, "CLAUDE.md" subsection) | yes |
| Work item | `docs/work/155/review.md` (attempt 1) | yes |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `85a9c09` (attempt 1) | `make claude-md-check` exit 1, 3,216 B over 1,536 ([#155 comment 7655155020](https://github.com/ae-lexs/realtime-messaging-platform/issues/155#issuecomment-7655155020)). Reproduced: the head's check on `21870ac:CLAUDE.md` exits 1, "3216 bytes, over the 1536-byte limit" | yes (green `d671d8d`, `1a89ddb`) |
| `de9f053` (attempt 2) | 24 passed, 6 failed ([#155 comment 7655517350](https://github.com/ae-lexs/realtime-messaging-platform/issues/155#issuecomment-7655517350)). Reproduced: `1a89ddb`'s check exits 0 on `de9f053`'s `blockquote-reference`, `indented-reference`, `multiline-target` and `html` fixtures | yes (green `0b57fea`, `81dab99`, `a7ee6e1`) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| CLAUDE.md ≤ 1,536 B, no forced reads | `CLAUDE.md` 1,524 B; `bash wt/scripts/claude-md-check.sh wt` exit 0 ("1524 bytes (limit 1536), 7 repo link(s), 1 http(s) link(s) not fetched, 0 refused"); no "read before any work" line | holds for the file as written; the check does not keep it so against `@path` imports (F1) |
| Every hard rule of today's file kept (spec solution 1) | Compared `21870ac:CLAUDE.md` L3-L66 with new L3-L17: CONTRIBUTING pointer (L3), Docker/toolbox (L13), seven gates (L14), Conventional Commits and working commits (L15), read/research/plan/surface/cite/skip (L16), the five don'ts (L14 wrapping and tests, L17 stubs, ADR conflict, over-engineering), ADRs via the matrix and PR0-DECISIONS (L9-L10) | holds (wording losses listed in the PR body's Trade-offs; N4) |
| Attempt 1 I2: ADR rule for any task | new `CLAUDE.md:10` "Anything: the [ADRs](docs/adr/) it touches, via the plan's traceability matrix" | holds (fixed) |
| Check: exit 1 over the limit, missing target (anchor stripped), absolute, `..`, reference-style | `scripts/claude-md-check.sh:57-59,71-76,113-118`; fixtures `too-big`, `missing`, `missing-anchor`, `absolute`, `escape`, `reference` | holds |
| Attempt 1 I1: refuse a missing-target link in every shape it doesn't read, fail closed | `:71-90` refuses any `]:`, any `](` with no `)` after it on the line, `<a[\s>]` and `(href\|src)\s*=`. The four I1 shapes are refused (fixtures `blockquote-reference`, `indented-reference`, `multiline-target` x2). Two shapes still pass: an HTML tag whose `href`/`src` and `=` sit on different lines (F2), and a Claude Code `@path` import (F1) | partly (F1, F2) |
| Exit 2 on usage, ROOT not a folder, CLAUDE.md missing/unreadable/empty, no relative link | `:36-52,64-69,124-126`; fixtures plus the test's unreadable, NUL and stub-grep cases | holds. Also tried: invalid UTF-8 (`\xff`) fails closed on macOS (`tr: Illegal byte sequence`, exit 2) and is read correctly under GNU grep in C and C.UTF-8 locales (exit 1 on the missing target) |
| http(s) counted, not fetched | `:105-106` | holds |
| Fixture suite, one per rule | `bash wt/scripts/tests/claude-md-check.test.sh`: "34 passed, 0 failed" (host); 33 passed + SKIP unreadable as root (toolbox) | holds |
| `make claude-md-check` in `ci-local`, `ci-fast`; suite in `script-test`; both steps of `claims-check` | `Makefile:59-61,133,137,219`; `.github/workflows/claims-check.yaml:35-39` | holds |
| CI green on the head | `gh pr checks 156`: 22 checks pass on `a7ee6e1`, `claims-check` and `script-test` included | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Check red on `main`, green on head; fixture suite passes; CI green | red reproduced (above); head exit 0; suite 34/0; 22/22 checks | yes |
| 2 | Before/after sizes in the PR body (flow.csv at done) | PR body What: 3,216 to 1,524 B; 163,089 B forced. Verified: 3,216 + 48,245 + 31,080 + 13,898 + 66,650 = 163,089 at `21870ac`; 163,089 / 4 ≈ 40,772 ≈ 40,800; 1,524 / 4 = 381 ≈ 380 | yes (pre-merge part) |
| D | Documents: `CLAUDE.md` (rewritten); `CONTRIBUTING.md` (CLAUDE.md subsection) | `CONTRIBUTING.md:572-578`. Matches the code on limit, link rules, exit codes, make target, job and fixtures. It says "CLAUDE.md never asks a session to read a document up front", which the check does not enforce against `@path` (F1); its HTML bullet lists the literal patterns (`<a`, `href=`, `src=`), which match the code, but the bullet's lead "a link to a missing file can't pass unread" does not hold (F2) | partly (F1, F2) |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go code in the diff |
| L2 Every PR-body claim links its source and holds | yes | "It refuses every link shape it doesn't read, so a link to a missing file can't pass unread ... an HTML link" does not hold (F2, F1). Line-range and proof-link slips (N2). Every other link opened and checked: script L12-L28, L71-L90; Makefile L59-L61, L133-L137, L219, L71-L73; workflow L35-L39; `CONTRIBUTING.md#claudemd`; old CLAUDE.md L5-L14, L14, L18-L31, L20, L24, L27, L31, L33-L42, L44-L46, L48-L58, L50, L60-L66, L62, L65; new L9-L10, L13-L17; test L42-L43, L44-L51, L50, L53-L57, L58-L61, L62-L105; `.golangci.yml` L1; GO.md L76, L100; EXECUTION_PLAN L35; `e28d9da` 2026-02-06; 37 B (`81dab99` 1,524 vs `1a89ddb` 1,487); 12 B room; 7 repo links; 34 tests |
| K1 Fail closed on unexpected input | yes | F1, F2 (pointer shapes neither read nor refused) |
| K2 `make` inherits `MAKEFLAGS` | no | new recipe is a direct script call; the test calls no make |
| K3 A failed step stops what follows | no | each `grep_lines` result is `\|\| exit $?` (`:72,79,86,93`); stub-grep tests at each of the four calls; test setup steps each checked |
| K4 Check after the thing exists | no | runs on the committed CLAUDE.md |
| K5 `$()` in values passed to make | no | recipe has no `$` |
| Public artifacts | no | `public-artifact-check.sh` on `pr-body.md` and comments 7655155020, 7655517350 (with the deny file): "clean (3 input(s), 17 patterns)" |
| ADR amendments | no | `adr-amendment-check.sh 21870ac a7ee6e1`: "no ADR changed", exit 0 |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | important; **safety: yes; in class (mistakes): yes** | The check neither reads nor refuses Claude Code's `@path` import, the pointer shape Claude Code itself follows. (a) `@docs/gone.md` (a missing target) passes; (b) `@CONTRIBUTING.md` passes, which loads a 49,895 B document into every session: the exact forced read this item removes, behind a 46 B CLAUDE.md. Both contradict `CONTRIBUTING.md:574` ("CLAUDE.md never asks a session to read a document up front") and the script header (`scripts/claude-md-check.sh:16-17`, "every pointer is one it checks (K1)"). In class: `@path` is Claude Code's documented way to point CLAUDE.md at a file, so an honest agent "restoring" a pointer is likely to write it. The spec named Markdown links only, so this is also a spec gap | `exp/import-missing/CLAUDE.md` ("Also read @docs/gone.md first."): exit 0, "1 repo link(s) ... 0 refused". `exp/import-big/CLAUDE.md` ("@CONTRIBUTING.md", the 49,895 B file copied in): exit 0, "46 bytes ... 0 refused". Same results in the toolbox image (GNU grep) | stops the item under the landing condition (in-class safety); for Alexis: refuse any `@` followed by a path character outside code (or any `@` at all, matching the check's refuse-what-you-don't-read style), plus fixtures for both cases |
| F2 | important; **safety: yes (fail-open); in class (mistakes): no** | An HTML link or image whose `href`/`src` and `=` sit on different lines, with `<a`/`<img` at the end of its line, passes with a missing target; GitHub renders each as a link to the missing file. The patterns are per line (`<a[\s>]` needs a following character on the same line; `(href\|src)\s*=` needs the `=` on the same line). Every instance found: (1) inline `<a`⏎`href`⏎`="gone.md">`; (2) the same as an HTML block on its own lines; (3) `<img`⏎`src`⏎`="gone.png">`, which GitHub wraps in `<a href="gone.png">`. Out of class: it needs two line breaks inside one tag, around a bare attribute name, which neither an honest writer nor a fill-wrapper produces (a wrapper breaks only full lines; `<a href="x">` has no space at `=`). The PR body's "It refuses every link shape it doesn't read, so a link to a missing file can't pass unread" and CONTRIBUTING.md:577's lead do not hold for these | `exp/html-split`, `exp/html-block`, `exp/img-split`: each exit 0, "1 repo link(s) ... 0 refused"; `gh api POST /markdown` renders `<a href="gone.md">b</a>` (1, 2) and `<a ... href="gone.png"><img src="gone.png" ...></a>` (3). Control: `exp/html-split2` (`HREF`⏎`=`⏎) renders a setext heading, not a link | follow-up list (out of class); a fix is a whole-file scan for `<a`/`<img` followed by whitespace or end of line, or `href`/`src` followed by optional whitespace and newlines then `=` |
| N1 | nice-to-have | `Makefile:205` `script-test` comment now names eight checks ("... govulncheck, claims, CLAUDE.md and pin checks") but still says "those seven checks run their rules in Docker"; the CLAUDE.md check is host bash with no Docker | `grep -l docker` finds docker in the other seven scripts, not `scripts/claude-md-check.sh` | fix the comment |
| N2 | nice-to-have | PR body slips (L2): (a) "fails closed ... or a file that links to no repo path ([L45-L69])": that case is `scripts/claude-md-check.sh:124-126`; (b) "renders all five fixtures": there are four fixture folders (five shapes; `multiline-target` holds two); (c) "Green on ... a7ee6e1 (a test name): suite 34 passed ..." links comment 7655517350, which reports green on `0b57fea`/`81dab99`, not `a7ee6e1` (the head's 34/0 and green CI hold, verified here); (d) the five don'ts "new L17": two of them (wrapping, tests) are on new L14 | PR body How Tested; `scripts/claude-md-check.sh:124-126` | fix in the body (no commit) |
| N3 | nice-to-have | `-e "${root}/${path}"` reads the local filesystem, not the repo: on macOS's case-insensitive filesystem `[a](A.MD)` passes with only `a.md` present (GitHub renders a link to `A.MD`, a 404 there), and an untracked or gitignored local file passes. CI's fresh Linux checkout refuses both, so local `ci-local` and CI can disagree. Also `[x](.)` counts as a repo link, so it satisfies "links to some repo path" (carried, attempt 1 N3) | `exp/case`: exit 0 on macOS and in the toolbox (bind mount from macOS) | list; optional `git ls-files` lookup |
| N4 | nice-to-have | Wording carried from attempt 1 N1: "Skip it for trivial fixes" (`CLAUDE.md:16`) reads as "skip citing", not "skip planning"; "Flag an ADR conflict" lost "to the user". The ADR line now sits under "When you change..." where the old file said "based on the task"; L16's "read the relevant docs before proposing" covers the rest | `CLAUDE.md:10,16,17`; `21870ac:CLAUDE.md:14,31,65` | where bytes allow |
| N5 | nice-to-have | `<picture><source srcset="gone.png">` passes (`srcset=` doesn't match `src\s*=`); GitHub renders a picture, not a link | `exp/srcset`: exit 0 | list |
| N6 | nice-to-have | 1,536 written in four places (carried, attempt 1 N5) | script `:31`, `Makefile:59`, `CONTRIBUTING.md:574`, test `:39-41` | list |
| P1 | pre-existing | `claims-check`, the job that runs this check, is not a required check (`CONTRIBUTING.md:570`), so a red CLAUDE.md check doesn't block a merge by branch protection | `CONTRIBUTING.md:570` | not in scope |

**False refusals** (not findings; documented in the script header `:12-28`, CONTRIBUTING.md:576-577 and the PR body's Trade-offs): a link title, a target with `(` or a space, a link split across lines, any `]:` in prose or code, `<a ` / `href=` / `src=` in prose, links inside code spans and fences. Also refused and not documented: a percent-encoded or entity-encoded target (`a%2Emd`, `gon&#101;.md` is read raw), which is a false refusal only, never a pass.

**Verdict: FAIL.** F1 is an in-class safety finding (an accepted pointer shape that restores a forced read and hides a missing target), which stops the item under the landing condition. F2 is a fail-open outside the `mistakes` class. Attempt 1's I1 shapes and I2 are fixed. No critical finding.

## Raise the bar (not blocking)

1. Make the check's model "refuse anything that could be a pointer unless it is the one shape read": `[text](path)` on one line. That folds F1, F2 and N5 into one rule instead of a list of patterns.
2. Look targets up with `git ls-files` (or `git cat-file -e HEAD:path`) so macOS and CI agree (N3).
3. A required-rules keyword list, so a later shrink can't silently drop a rule (carried, attempt 1).
4. Define LIMIT once; the test reads it from the script (carried).
5. Ask an admin to make `claims-check` required (P1).

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings (F1, F2 open)
- [ ] Every document in the definition of done updated and matching the code (CONTRIBUTING.md partly: F1, F2)
- [ ] Head still green after this commit: <check run link>

## Changelog

| Date | Change |
|---|---|
| 2026-12-12 | Review attempt 2 of PR #156 against #155. |
