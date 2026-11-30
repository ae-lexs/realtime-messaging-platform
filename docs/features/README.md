# Module 1: identity and membership

Module 1 lets a person **sign in with their phone number**, **talk to others** in direct chats and groups they manage, and **see all their chats** on one screen. Everything later in the platform builds on it: every message will be checked against the membership records kept here. Each document below describes one capability: what it does, its rules, its data, how we know it works, and how to operate it.

```mermaid
flowchart LR
    SI["Sign-in<br/>code, sessions, refresh, logout"]
    CM["Chats and members<br/>direct, groups, roles, mute"]
    CL["Chat list<br/>every chat, as the caller sees it"]
    FS[("Firestore<br/>users, sessions, chats, memberships")]
    RD[("Redis<br/>rate limits, revocation")]
    MSG["Messaging, later modules<br/>checks the sender's membership"]
    SI --> FS
    SI --> RD
    CM -->|"every request carries<br/>a sign-in token"| RD
    CM --> FS
    CL --> FS
    FS -.-> MSG
```

| Capability | What it covers |
|---|---|
| [Sign-in](sign-in.md) | One-time codes, account creation, sessions, token refresh and reuse detection, logout |
| [Chats and members](chats-and-members.md) | One direct chat per pair, groups up to 100, owner/admin/member, mute, authorization |
| [Chat list](chat-list.md) | The per-caller home screen in at most three database round trips |

## Operating basics

- **The tool:** [`scripts/inspect.sh`](../../scripts/inspect.sh), run from the repo root with `export PROJECT_ID=…` against a deployed stack. Every subcommand is a read. By default it reads with your own account, so it is read-only by promise. Set `IMPERSONATE_SA=<viewer service account email>` and every call, `logs` included, runs as that account instead: read-only by credential. If the impersonation isn't in effect, it stops before reading anything. It redacts the project ID and project number, and cuts secrets to 8 characters, so its output is safe to publish.
- **The base Logging filter:** `NS='resource.type="k8s_container" resource.labels.namespace_name="messaging"'`. Cloud Logging maps the app's `level` to `severity`.
- **Cloud Trace quota:** reads are scarce. A `ListTraces` call costs 25 of 300 units per minute ([quotas](https://cloud.google.com/trace/docs/quotas)), and an open Trace Explorer tab draws on the same quota. `inspect.sh` retries a 429.
- **Firestore's own metrics** work with PromQL (`firestore_googleapis_com:document_read_count`), with up to 240 s delay. On 2026-11-22 they showed 313 reads and 70 writes over 6 h, project-wide.
- **Dashboards:** the golden-signals dashboard is `terraform/modules/dashboards` (#60): Cloud Monitoring, every panel PromQL, created by `make deploy` and destroyed by `make teardown`. Tiles per `rpc.method`, REST and gRPC: traffic; server-fault errors (REST `5xx`; gRPC `UNKNOWN`, `DEADLINE_EXCEEDED`, `UNIMPLEMENTED`, `INTERNAL`, `UNAVAILABLE`, `DATA_LOSS`) and client errors, as ratios; latency p50/p95/p99 over successful requests and p95 of failed ones; CPU and memory against requests per container. `scripts/dashboard-check.sh` keeps it PromQL only. Every service records `http.server.request.duration` (REST by `rpc.method`; `/healthz` excluded; `server.address` is the service, never the client's `Host`), and every service with a gRPC port (today chatmgmt) also records `rpc.server.call.duration`: [ADR-012 v1.2 §1.3](../adr/ADR-012.md#13-metric-naming-conventions).
- **Cancelled and timed-out calls** (#70): `errmap` decides by the request's own context. If the request was cancelled or ran past its deadline, a cancellation (Go `context.Canceled` or a downstream gRPC `Canceled`) is `CANCELLED` (REST 499) and a deadline is `DEADLINE_EXCEEDED` (REST 504), ahead of any joined domain error. Otherwise the domain mapping applies, a deadline is still `DEADLINE_EXCEEDED`, and a cancellation the caller didn't make is `INTERNAL`. The dashboard's server-fault tile counts `DEADLINE_EXCEEDED`/504 and not `CANCELLED`/499, and `scripts/dashboard-check.sh` pins that.
- **Writing PromQL for these series** (live read, 2026-11-30, #47): see [ADR-012 v1.3 §1.3](../adr/ADR-012.md#13-metric-naming-conventions). Managed Prometheus keeps the dots in metric names and label keys. Select with `{__name__="http.server.request.duration_count"}` (underscore forms match nothing), quote label keys (`by ("rpc.method")`), and never use a regex on `__name__` (refused). The gRPC status key is `rpc.response.status_code` (`OK`, `INTERNAL`, …); REST's is `http.response.status_code`. Unrouted REST requests carry no `rpc.method`.

## Open design questions

1. ~~**Which plane owns Chat Mgmt?**~~ **Resolved 2026-11-29 (#51):** no plane. ADR-014 and ADR-016 already called it cross-cutting, and [ADR-012 v1.1 §1.3](../adr/ADR-012.md#13-metric-naming-conventions) makes that the documented exception: its 10 counters keep their names, and the service is identified by `job`, not a prefix. Instrumentation-library metrics keep their OpenTelemetry names, so the prefix no longer blocks the golden signals.
2. **What is the unit being measured?** The counters count events, the SLOs are per request, and the gates count operations. [Doubt] For this module the SLO unit should be the request, by method and status; per-user questions belong in traces and logs. **Correction (2026-11-29, #51):** `otelgrpc` alone would not produce it. REST requests are dispatched in process (`cmd/chatmgmt/main.go`) and never reach a gRPC stats handler, so the REST path is measured by `otelhttp` at the HTTP mux (`http.server.request.duration`), as ADR-012 v1.1 requires. The gRPC port is measured by `otelgrpc` (`rpc.server.call.duration`). **Wired (2026-11-29, #48):** both histograms carry the RPC name as `rpc.method`, so the SLO unit can be the RPC request on either path.
3. **Should any replayed renewal token end the session?** RFC 9700 treats any invalidated refresh token as a breach; we act only on the previous one, on bounded-storage grounds that may no longer hold now that sessions live in Firestore.

## Cross-cutting open items

| Item | Notes |
|---|---|
| Golden signals: ~~naming decision, then `otelgrpc` and `otelhttp`, then a dashboard (#60)~~ | Naming decided in ADR-012 v1.1 (#51); wired in #48; the stored form read live on 2026-11-30 (#47); the dashboard is `terraform/modules/dashboards` (#60) |
| A telemetry *gate* that asserts counter deltas | [`m1-telemetry.log`](../artifacts/evidence/m1-telemetry.log) reports values rather than asserting them |
| REST JSON conventions vs ADR-006 (envelope, enum names, `Timestamp`, omitted unset fields) | Affects every endpoint |
| Outdated comment: the code says GKE's managed OpenTelemetry has no gRPC endpoint | Google now lists `:4317`; the HTTP exporters still work |
| Teardown: make the TTL-field `state rm` part of `scripts/teardown.sh` | **Measured 2026-11-22** ([`m1.1-teardown.log`](../artifacts/evidence/m1.1-teardown.log)): with both TTL fields removed from state first, the database's destroy took **1 s** and the ~6-min field deletion disappeared; the API then showed no database, 0 resources in state and nothing billable. Teardown is now bound by the network (subnetwork 15m47s of a 26m46s total), not Firestore. One run, with no same-day control run without `state rm` |

## Lessons

1. **Decide what to measure before wiring export.** Traces and counters reached Google's backends before anyone chose the questions they answer.
2. **A gate must name the mechanism, not just the outcome.** "Exactly one chat" passed while the protection it was credited to never fired.
3. **Measure premises before building on them.** Twice, an ADR's reason was measured false.
4. **Some defects only exist in a live deploy:** an ungrantable permission, a blocked reissue, and booleans missing from REST responses.
5. **A claim without an artifact decays.** Three gates lived only in prose until they were logged.
6. **A passing Go test is silent.** To use a test as evidence, run it with `-v` and `t.Logf` the observed values.

**History:** first written as one Module 1 Feature Dossier (v1.0–v1.4, 2026-11-22), then split into these capability documents in PR #32. Milestone status lives in the [execution plan](../EXECUTION_PLAN.md).
