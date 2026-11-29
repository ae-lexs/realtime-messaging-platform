---
id: 40
title: "M1.4: Idempotency-Key (ADR-006)"
stage: execute
issue: https://github.com/ae-lexs/realtime-messaging-platform/issues/40
pr: https://github.com/ae-lexs/realtime-messaging-platform/pull/41
branch: docs/work-40-m1.4
repo: ae-lexs/realtime-messaging-platform
artifacts:
  - https://github.com/ae-lexs/realtime-messaging-platform/issues/40
  - docs/work/40/context.md
  - https://github.com/ae-lexs/realtime-messaging-platform/pull/41
stages:
  - name: context
    entered: 2026-11-29T03:45:50Z
    left: 2026-11-29T03:47:00Z
    gate_evidence: https://github.com/ae-lexs/realtime-messaging-platform/blob/e6d4219/docs/work/40/context.md
  - name: spec
    entered: 2026-11-29T03:47:00Z
    left: 2026-11-29T03:56:43Z
    gate_evidence: https://github.com/ae-lexs/realtime-messaging-platform/issues/40  # Decision section: D1-D4 answered by Alexis; 422-vs-409 cited to ADR-006
  - name: execute
    entered: 2026-11-29T03:56:43Z
    left: null
    gate_evidence: null
updated: 2026-11-29T03:57:30Z
external_updated: 2026-11-29T03:56:43Z
---

# Work item 40: M1.4, Idempotency-Key (ADR-006)

<!--
Manifest template v0.2 (ae-lexs/ai-software-factory, templates/manifest.md).
A stage's `left` is set only together with `gate_evidence`. The issue is the
source of truth: sync from it before acting; write to it first, then here.
-->

The spec is the issue body. The context is `context.md`. No code at this stage.

## Log

| When (UTC) | Stage | Change |
|---|---|---|
| 2026-11-29T03:45:50Z | context | Issue #40 created at `stage:context`. Reading of ADR-006 §10, the plan and the code started about 2 min earlier, before the issue existed, so the recorded interval understates context work by about 2 min. |
| 2026-11-29T03:47:00Z | context → spec | Gate: `context.md` committed (`e6d4219`) with 8 evidence records, 5 predictions and listed unknowns; every claim cited; committed evidence only, no deploy. |
| 2026-11-29T03:47:53Z | spec | Spec written into #40. Labels `stage:spec` and `needs-human-approval`. Four decisions (D1–D4) wait for Alexis. The gate stays shut. |
| 2026-11-29T03:56:43Z | spec → execute | Gate: Alexis answered D1–D4 (recorded in #40). The IETF 422-versus-409 question is decided by ADR-006 §10.2 (409 for a different body) and §10.4 (concurrent same key: one commits, the rest replay), so it is cited. `needs-human-approval` removed; `stage:execute`. |
