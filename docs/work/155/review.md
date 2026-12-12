---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#155
created: 2026-12-12
---

# Work item 155: review against the ticket

**Spec source:** `docs/work/155/spec.md` (spec `schema_version: 1`). **Diff:** PR #156, `main...1a89ddb` (base `21870ac`).
**Reviewer:** fresh-context Claude subagent, 2026-12-12. Context given: the spec, the diff and the PR body; read-only access to the head worktree, `git show 21870ac:CLAUDE.md`, the review lenses and Known failure classes; it ran the check, the fixture suite and `claims-check.sh`, and tried edge cases in a scratch folder. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. Nice-to-have: the first evidence row is "See context.md E1-E5" with empty columns |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes, three rows cited |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes (1-3, D) |

**Grade:** usable as is.

## Diff stat

| Area | Files | Inside the predicted set? |
|---|---|---|
| Entry point | `CLAUDE.md` | yes |
| Check | `scripts/claude-md-check.sh`, `scripts/tests/claude-md-check.test.sh`, `scripts/tests/fixtures/claude-md-check/` | yes |
| Wiring | `Makefile`, `.github/workflows/claims-check.yaml` | yes |
| Docs | `CONTRIBUTING.md` | yes |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `85a9c09` | `make claude-md-check` exit 1, 3,216 B over 1,536 (#155 issuecomment-7655155020) | yes (green `d671d8d`, `1a89ddb`) |

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| CLAUDE.md ≤ 1,536 B, no forced reads | `CLAUDE.md` 1,487 B; check exit 0 on head, exit 1 on `21870ac` | holds |
| Every hard rule kept | old `CLAUDE.md:14` "read the relevant ADRs using the traceability matrix" narrowed to "Scope or a milestone" (new L8) | does not hold (I2) |
| Missing link targets refused; unexpected shapes refused (K1) | multi-line link, blockquote and deeply indented reference definitions pass unchecked | does not hold (I1) |
| Wiring: make target, ci-local/ci-fast, script-test, `claims-check` job | `Makefile:59-61,133,137,219`; `claims-check.yaml:35-39` | holds |
| PR body numbers and line links | bytes, totals, ranges all resolve | holds (two nice-to-have wording points) |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Red on `main`, green on head, CI green | issuecomment-7655155020; 22/22 checks on `1a89ddb` | yes |
| 2 | Before/after sizes in PR body | PR #156 What | yes (flow.csv at done) |
| D | Documents: `CLAUDE.md`, `CONTRIBUTING.md` | `CONTRIBUTING.md:572-577` matches the code except the reference-link promise (I1) | partly (I1) |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| K1 fail closed on unexpected input | yes | `scripts/claude-md-check.sh:56,65` (I1) |
| K2-K5 | no | recipe has no `$`, no nested make; test `cp`/`chmod` checked |
| L2 every PR-body claim links its source and holds | yes | "Every hard rule of the old file is in the new one" (I2) |
| Other lenses (crypto, concurrency, Go) | no | no Go code in the diff |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| I1 | important, **safety (in class: mistakes)** | The check fails open on Markdown it doesn't read: a link whose destination starts on the next line (`[b](` / `gone.md)`, also `<gone.md>)`), a reference definition in a blockquote (`> [1]: gone.md`), one indented more than 3 spaces in a nested list. Each passes with a missing target. CONTRIBUTING.md:576 and the script header promise reference links are refused | `scripts/claude-md-check.sh:56` (`^ {0,3}\[`), `:65` (per-line `\]\([^)]*\)`); reviewer repro fixtures | execute attempt 2: refuse a `](` with no `)` on its line; definitions `^[ \t>]*\[[^]]+\]:`; fixtures each |
| I2 | important | Old L14 "read the relevant ADRs using the traceability matrix" narrowed to scope/milestone changes; the PR body claims every rule kept | old `CLAUDE.md:14@21870ac`, new `CLAUDE.md:8` | execute attempt 2: ADR pointer for any change |
| N1 | nice-to-have | Lost detail: L20 research sources/timing; L24 "plan mode"; L31 trivial examples, "Skip it" ambiguous; L50 "All commands"; L62 Principle 1 pointer; L65 "to the user" | old `CLAUDE.md` | attempt 2 where bytes allow |
| N2 | nice-to-have | False refusals: links in code spans/fences checked; `(` in a target; a link title read as space; undocumented | reviewer edge cases | document or leave |
| N3 | nice-to-have | Not checked: HTML `<a href>`, backticked file names; `[x](.)` counts as a repo link; NUL byte gives garbled message (exit 1) | reviewer edge cases | list |
| N4 | nice-to-have | `spaced` fixture trips both the space and the angle test; one fixture each | `fixtures/claude-md-check/spaced/CLAUDE.md:3` | attempt 2 |
| N5 | nice-to-have | 1536 written in four places | script `:23`, Makefile `:59`, CONTRIBUTING `:574`, tests | list |
| N6 | nice-to-have | PR body: "Makefile L34-L36" is not where "v2, strict" lives (`.golangci.yml`); "link-free input" is loose (http-only also exit 2) | PR #156 body | fix in body |
| P1 | pre-existing | CONTRIBUTING "Pull Request Checks" list has no `claims-check` entry | `CONTRIBUTING.md:541-559` | not in scope |

**Verdict:** FAIL (I1, I2). No critical finding.

## Raise the bar

1. Fixtures for every fail-open shape in I1.
2. A required-rules keyword list in the check, so a future shrink can't silently drop a rule.
3. Skip code spans and fences before matching links, or document that they are checked.
4. Split `spaced`; add a link-with-title fixture.
5. Define LIMIT once; the test reads it from the script.
