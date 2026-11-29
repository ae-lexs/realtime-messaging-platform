# Work item 51: review against the ticket (review attempt 2 on 53125a0)

**Spec source:** the spec (issue #51 and its decision comments), with Alexis's answers of 2026-11-29 ([comment](https://github.com/ae-lexs/realtime-messaging-platform/issues/51#issuecomment-7260640255)) taken as authoritative. **Diff:** PR #53, `main...53125a0` (base `170f249`; commits `513492e` red, `6a3cd9c` green, `53125a0` attempt-1 fixes).
**Reviewer:** Claude (review stage), 2026-11-29, context given: the spec, the decisions, the diff and the PR body; it also read repo files at the head and upstream sources to check claims. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes. Measurement plan is "none", with a reason (documents only; the stored form of a dotted name is #48's first step). |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes, after the decision comment: D1 = b plus "REST traffic dispatched in process must be instrumented too (`otelhttp` at the mux); #48 carries the wiring"; D2 = c, no rename. |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Row D names `docs/adr/ADR-012.md` and `docs/features/README.md`. |

**Grade:** usable with one known gap. The spec (and the D2 answer, which repeats it) says the cross-cutting names come from "ADR-015 and ADR-016". ADR-015 names none of them. The `security_` counters are in ADR-013 §6.4 (`docs/adr/ADR-013.md:1181-1184`), and the `auth_` counters exist only in code (`internal/chatmgmt/app/auth_service.go:30-34`; no ADR names `auth_otp_requests_total`, `auth_token_minted_total` or `auth_session_created_total`). The diff follows the sources, not the slip, which keeps D2's intent (no rename, identified by `job`).

## Diff stat

`git diff --stat origin/main HEAD`: 3 files, 35 insertions, 5 deletions.

| Area | Files | Inside the predicted set? |
|---|---|---|
| ADR | `docs/adr/ADR-012.md` (+27/-1) | yes |
| Feature docs | `docs/features/README.md` (+4/-4) | yes |
| Red proof | `docs/work/51/red-1.log` (new) | yes (factory convention) |
| Code | none (`git diff --stat origin/main HEAD -- '*.go'` is empty) | yes: the spec puts no code in this item |

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `513492e` | `docs/work/51/red-1.log`: `FAIL docs/adr/ADR-012.md` / `R1 decision text changed, but no new Changelog row`, `exit=1` | yes: `6a3cd9c` adds the Changelog row and the `Amended`/`Published` lines, and the check passes from there |

## Mechanical checks

| Check | Result |
|---|---|
| `scripts/adr-amendment-check.sh origin/main HEAD` at `53125a0` | `ok   docs/adr/ADR-012.md` / `adr-amendment-check: passed (1 ADR(s))`, exit 0 |
| Public-artifact check over the PR body and the two #51 comments (spec gate, decisions) | `public-artifact-check: clean (3 input(s), 17 patterns)`, exit 0 |
| Source of record vs published `docs/adr/ADR-012.md` (`cmp`) | no output, exit 0: byte-identical |
| PR checks on `53125a0` (read once) | 14/14 SUCCESS, including `adr-amendment`, `gitleaks`, `CI Passed` |

## Claims checked against the diff

| Claim (ADR v1.1, README, PR body) | Where it holds | Result |
|---|---|---|
| Original §1.3 sentence kept, struck through | `docs/adr/ADR-012.md:208`, `~~All metrics follow Prometheus naming conventions with plane prefixes:~~` | holds |
| `otelgrpc` v0.70.0 default is `rpc.server.call.duration`, unit `s` | [`config.go`](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/google.golang.org/grpc/otelgrpc/v0.70.0/instrumentation/google.golang.org/grpc/otelgrpc/config.go) L37 (`semconvModeNew ... // Default`); [`stats_handler.go`](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/google.golang.org/grpc/otelgrpc/v0.70.0/instrumentation/google.golang.org/grpc/otelgrpc/stats_handler.go) L17, L79 (`rpcconv.NewServerCallDuration`, semconv v1.43.0); opentelemetry-go v1.46.0 [`semconv/v1.43.0/rpcconv/metric.go`](https://github.com/open-telemetry/opentelemetry-go/blob/v1.46.0/semconv/v1.43.0/rpcconv/metric.go) L252 name, L257 `"s"` | holds |
| Old default `rpc.server.duration` (ms, semconv v1.37.0), selected by `rpc/old` | `stats_handler.go` L15, L70; `config.go` L100; opentelemetry-go v1.46.0 `semconv/v1.37.0/rpcconv/metric.go` L547 name, L568 `"ms"` | holds |
| gRPC attributes `rpc.method`, `rpc.response.status_code` | `otelgrpc/internal/parse.go` L27 (`semconv.RPCMethod`); `stats_handler.go` L381, L383 (`semconv.RPCResponseStatusCode`); keys at `semconv/v1.43.0/attribute_group.go` L13095, L13124 | holds |
| `otelhttp` v0.70.0 emits `http.server.request.duration`, unit `s` | [`internal/semconv/server.go`](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/net/http/otelhttp/v0.70.0/instrumentation/net/http/otelhttp/internal/semconv/server.go) L24, L56; `semconv/v1.43.0/httpconv/metric.go` L1724 name, L1729 `"s"` | holds |
| HTTP attributes `http.request.method`, `http.response.status_code`, `http.route` | `server.go` L401, L416, L420; keys at `attribute_group.go` L7259, L7333, L7367 | holds |
| `http.route` comes from the mux pattern, so a handler mounted at `/v1/` reports `/v1/` | `server.go` L392-393 (`route = httpRoute(req.Pattern)` when no route is passed); `otelhttp/handler.go` L203-214 passes no `Route`; the gateway is mounted at `deps.HTTPMux.Handle("/v1/", gwMux)` (`cmd/chatmgmt/main.go:206`) | holds |
| REST dispatches in process, so a gRPC stats handler never sees it | `cmd/chatmgmt/main.go:191-206` at `170f249` (`Register…HandlerServer` on `gwMux`, and the comment at L197-200) | holds; the cited range is off by one (N1) |
| `chat_`, `membership_`, `direct_chat_` named by ADR-016 §10 | `docs/adr/ADR-016.md:649-662` ("extend ADR-012's observability framework", L651) | holds |
| `security_` named by ADR-013 §6.4 | `docs/adr/ADR-013.md:1175` (heading), L1181-1183 | holds |
| `auth_` defined in code only | `internal/chatmgmt/app/auth_service.go:30-34`; no `auth_otp_requests_total`, `auth_token_minted_total`, `auth_session_created_total` in `docs/adr/` | holds |
| 10 Chat Management counters | `auth_service.go:30-40` (6) and `chat_service.go:28-34` (4) | holds |
| Chat Management is cross-cutting | `docs/adr/ADR-014.md:385, 387`; `docs/adr/ADR-016.md:761` | holds |
| "No SLI formula changes: §2.3 and Appendix D use application metrics only" | §2.3 (`docs/adr/ADR-012.md:352-432`) uses `durability_ack_sent_total`, `gateway_send_latency_seconds_bucket`, `gateway_send_total`, `fanout_delivery_latency_seconds_bucket`; Appendix D (L1581-1638) uses `durability_ack_sent_total`, `durability_persist_total` and the same two histograms. No library metric appears. | holds |
| Decision Driver 7 names OpenTelemetry semantics and Prometheus naming | `docs/adr/ADR-012.md:56` | holds |
| v1.0 row: the ADR-021 note was added 2026-07-24 in `f9607c1` | `git log -L4,4:docs/adr/ADR-012.md` gives `f9607c1 2026-07-24` | holds |
| Evidence link: decision comment | issue comment 7260640255, by `ae-lexs`, 2026-11-29T18:38:20Z, D1 b and D2 c | holds |
| `Published` header line follows an existing convention | `docs/adr/ADR-006.md` carries the same line | holds |

## Decisions implemented

| Decision | Where | Result |
|---|---|---|
| D1 b: library metrics keep semantic-convention names; §1.3 prefixes govern application metrics only | `docs/adr/ADR-012.md:210, 224-229, 231` (last two sentences); Changelog L1740 item (1) | implemented |
| D1 addition: REST dispatched in process is instrumented with `otelhttp` at the HTTP mux; #48 carries the wiring | `docs/adr/ADR-012.md:229` (REST row), L231 ("Every request path is instrumented"); Changelog item (2); #48's body lists "`otelgrpc` on the gRPC server and `otelhttp` on the REST mux, with a test that pins the metric names" | implemented |
| D2 c: documented exception for cross-cutting services, no prefix, identified by `job`, no rename | `docs/adr/ADR-012.md:222` (table row), L233; Changelog item (3); no code renamed | implemented |
| Nothing beyond scope | no code, no instrumentation, no dashboard in the diff | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Alexis answers D1 and D2 on #51, attributed and dated | issue comment 7260640255 | yes |
| 2 | ADR-012 v1.1 authored in the source of record, then published byte-identical | `cmp` exit 0; `Published` line at `docs/adr/ADR-012.md:9` | yes |
| 3 | `adr-amendment` green on the PR head | `adr-amendment SUCCESS` on `53125a0`; local run passes | yes |
| 4 | #48's body cites the amendment and drops the naming dependency | #48 body: "Naming is decided in #51 (ADR-012 v1.1, PR #53)"; its dependency line reads "#51 (naming decided; PR #53 publishes ADR-012 v1.1)" | yes |
| D | Documents: `docs/adr/ADR-012.md`, `docs/features/README.md` | ADR §1.3, header, Changelog. README L33 (Dashboards line points to v1.1 §1.3 and #48), L37 (question 1 struck through and resolved: no plane, identified by `job`, 10 counters keep their names), L38 (question 2 corrected: REST needs `otelhttp`, `http.server.request.duration`; gRPC uses `rpc.server.call.duration`), L45 (golden-signals row: naming struck, `otelgrpc` and `otelhttp`, #48). The two documents agree with each other and with the ADR. | yes |

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| N1 | nice-to-have | The in-process dispatch citation `cmd/chatmgmt/main.go` at `170f249`, L196–L199 is off by one. L196 is blank; the comment is L197-200 and the in-process registration is L201 (the gateway mount is L206). | `docs/adr/ADR-012.md:1740` (Changelog evidence); PR body "Every request path" bullet | Cite L197–L201 (or L191–L206 for the whole bridge). The source of record must change first and be republished byte-identical; if that costs another `adr-amendment` cycle, fix it in the next ADR-012 amendment instead. |
| N2 | nice-to-have | Appendix A.1 is titled "Complete Metric List" but lists neither the instrumentation-library metrics nor the Chat Management counters that v1.1 now admits. A reader of A.1 alone would miss both families. | `docs/adr/ADR-012.md:1230` | Add a two-line note under A.1 pointing to §1.3 (library metrics) and to ADR-016 §10, ADR-013 §6.4 and `internal/chatmgmt/app/auth_service.go` (cross-cutting). Can ride with #48's amendment. |

## Raise the bar (not blocking)

- **For #48, the route attribute:** `otelhttp` puts caller-supplied attributes (labeler, `metricAttributesFn`) *before* the route it derives from `req.Pattern` (`internal/semconv/server.go` L399-420), and `attribute.NewSet` keeps the last value of a duplicate key (opentelemetry-go v1.46.0 `attribute/set.go` L173, L249). So an `http.route` set through the labeler is overwritten by `/v1/`. The grpc-gateway pattern has to reach `req.Pattern` itself or be set where no mux pattern exists. The ADR's "grpc-gateway's pattern has to be passed in" is correct; #48's spec should name the mechanism and test it.
- The `Status` header line still reads "Accepted (amended by ADR-021)". The new `Amended` line covers v1.1, but a reader scanning the status alone does not see it.
- `chat_authz_denials_total` (`internal/chatmgmt/app/chat_service.go:32`) is not in ADR-016 §10's table. The v1.1 text covers it (the `chat_` family), but the metric itself is documented only in code, like the `auth_` counters.
- Pre-existing, outside this item: §1.3's table gives the Connection plane the prefix `gateway_` while the standard labels use `connection`. Not touched by v1.1, noted for whoever next amends §1.3.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: re-read the check runs on the commit that adds this file

**Verdict: pass.**

## Changelog

| Date | Change |
|---|---|
| 2026-11-29 | Review attempt 2 of PR #53 against #51, on `53125a0`. Pass; two nice-to-have findings (N1 line reference, N2 Appendix A.1 pointer). |
