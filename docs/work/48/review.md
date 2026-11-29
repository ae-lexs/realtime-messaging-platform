---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#48
created: 2026-11-29
---

# Work item 48: review attempt 2 on 8a1ad2a

**Spec source:** the spec (issue #48 and its decision comments; the answers to D1–D4 of 2026-11-29 are authoritative: D1 a, not in this PR; D2 a, REST labelled with the RPC name only, from the gateway, with the ADR-012 amendment in this PR; D3 a, split, the dashboard is #60; D4 a). **Diff:** PR #61, `main...8a1ad2a` (base `bc9622b`; `23c48c4` red, `03e481a` implementation, `0249e0c` red, `8a1ad2a` fix for review attempt 1).
**Reviewer:** the factory's review stage, 2026-11-29, fresh context: the spec, the decisions, the diff and the PR body, plus a read-only head checkout and upstream sources at the pinned tags (otelhttp and otelgrpc v0.70.0, grpc-gateway v2.30.0). The whole PR is reviewed, not only the last commit. **Attempt:** 2

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Yes |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | D1–D4 answered on #48, all "a". D3 a moves the dashboard and the live read to #60 and #47 |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes. Item 3 (the live read) is out of this PR under D3 a |

**Grade:** usable with one gap. D2 a's mechanism, "a grpc-gateway middleware", cannot read the RPC name. The PR's recorded exception 1 replaces it with a `runtime.WithMetadata` annotator and keeps D2's outcome; checked below.

## Diff stat

`git diff --stat origin/main...HEAD`: 14 files, +387 / −13.

| Area | Files | Inside the predicted set? |
|---|---|---|
| Shared server wiring | `internal/server/server.go`, `internal/server/instrument.go`, `internal/server/instrument_test.go` | yes |
| REST label | `internal/chatmgmt/port/rest_options.go`, `rest_options_test.go`, `rpc_method_label.go`, `rpc_method_label_test.go` | yes |
| Module file | `go.mod`: `otelgrpc` and `otelhttp` move from `// indirect` to direct, both still v0.70.0; `go.sum` has a 0-line diff | yes |
| Documents | `docs/adr/ADR-012.md`, `docs/features/README.md` | yes (ADR-012 by D2 a) |
| Work logs | `docs/work/48/red-1.log`, `red-2.log`, `green-1.log`, `green-2.log` | yes |

No `.github/`, no `terraform/`, no `scripts/`, and no changed file carries a `# shared-from:` header.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `23c48c4` | `docs/work/48/red-1.log`: `internal/server` fails to build (`grpcServerOptions`, `instrumentHTTP` undefined); `internal/chatmgmt/port` fails by assertion, "REST request has no rpc.method" | yes, before `03e481a` |
| `0249e0c` | `docs/work/48/red-2.log`: `TestHTTPServerAddressComesFromTheServiceNotTheClient` fails to build (`instrumentHTTP` takes no server name yet) | yes, before `8a1ad2a` |

## Claims checked against the diff

| Claim | Where it holds | Result |
|---|---|---|
| `otelgrpc` is the gRPC server's stats handler | `internal/server/server.go:194`, `instrument.go:27` (`grpcServerOptions`) | holds. Only `cmd/chatmgmt/main.go:42` sets `GRPCPortFromConfig`, so only chatmgmt can record `rpc.server.call.duration` |
| `otelhttp` wraps the shared HTTP mux of all four services | `server.go:118` | holds |
| Global meter provider installed before use | `Run` calls `initOTEL` (ending in `otel.SetMeterProvider`, `internal/observability/metrics.go:60`) before `newGRPCServerIfConfigured` and before `httpSrv` is built | holds |
| `/healthz` excluded | `instrument.go:50`; otelhttp runs its filters first and passes a rejected request straight to the handler ([handler.go](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/net/http/otelhttp/v0.70.0/instrumentation/net/http/otelhttp/handler.go)). The kubelet probes and the load-balancer health check use `/healthz` (`k8s/base/*.yaml`, `k8s/base/backendconfig.yaml`) | holds |
| Metrics only: no spans, no propagation | both libraries get `WithTracerProvider(noop)` and `WithPropagators(empty composite)` (`instrument.go:31-32`, `48-49`). The global propagator that `internal/observability/tracer.go:66` installs is not read: otelhttp uses its configured propagators. No test pins this (mutant m5) | holds |
| `WithServerName` fixes `server.address` and `server.port` (review attempt 1 F1) | `instrument.go:47`, `server.go:118,179-185`. otelhttp takes host and port from the server name and falls back to `req.Host` for the port only when the name has none ([server.go L364–L376](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/net/http/otelhttp/v0.70.0/instrumentation/net/http/otelhttp/internal/semconv/server.go#L364-L376)). `serverName` always gives `name:port` for a TCP listener; its error branch returns the bare name, which would bring the client's port back, but `net.Listener.Addr()` of a TCP listener always has a port (see F2) | holds |
| Every other attribute derived from client input is bounded | `http.request.method`: `standardizeHTTPMethod` maps anything outside the nine standard methods to `_OTHER` ([util.go L120–L128](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/net/http/otelhttp/v0.70.0/instrumentation/net/http/otelhttp/internal/semconv/util.go#L120-L128)). `url.scheme`: `http` or `https` from `req.TLS`. `network.protocol.name`/`version`: from `req.Proto`, which `net/http` accepts only as `HTTP/1.x` (or `HTTP/2.0` over h2). `http.response.status_code`: written by the server. `http.route`: the registered mux pattern, or none on a 404 ([server.go L392–L421](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/net/http/otelhttp/v0.70.0/instrumentation/net/http/otelhttp/internal/semconv/server.go#L392-L421)). `rpc.method`: below. No client IP, user agent or path reaches a metric attribute | holds |
| REST labelled with the RPC name only, from the gateway (D2 a) | `rpc_method_label.go:27-36`, registered by `runtime.WithMetadata` (`rest_options.go:23`) | holds |
| Recorded exception 1: a `runtime.Middleware` cannot see the RPC name | `Handle` wraps the generated handler in the middleware chain ([mux.go L383–L386](https://github.com/grpc-ecosystem/grpc-gateway/blob/v2.30.0/runtime/mux.go#L383-L386)); the RPC name is set at the top of `annotateContext` ([context.go L137](https://github.com/grpc-ecosystem/grpc-gateway/blob/v2.30.0/runtime/context.go#L137)), which the generated handler calls inside the chain; annotators run at [L205](https://github.com/grpc-ecosystem/grpc-gateway/blob/v2.30.0/runtime/context.go#L205) | holds |
| Label format matches `otelgrpc`'s `rpc.method` | `TrimPrefix("/")` of `/package.Service/Method`; `otelgrpc` uses `fullMethod[1:]` in its default (v1.43.0) mode ([parse.go](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/google.golang.org/grpc/otelgrpc/v0.70.0/instrumentation/google.golang.org/grpc/otelgrpc/internal/parse.go)). No manifest sets `OTEL_SEMCONV_STABILITY_OPT_IN` | holds |
| `rpc.method` on REST is bounded | the value comes only from the generated handlers' string literals; an unmatched path never reaches one | holds |
| `rpc.method` on the gRPC port is bounded | `otelgrpc` records the method name the caller sends, unknown methods included, so any caller can mint series. The port is `ClusterIP` only (`k8s/base/chatmgmt.yaml:112-114`); the Ingress's only backend is the gateway (`k8s/base/ingress.yaml`) | holds for today's exposure (raise the bar) |
| Count pin 4 → 5 (recorded exception 2) | `rest_options_test.go`; the new option has its own behaviour test (mutant m2) | holds, not a weakened check |
| README and PR body: which services record which metric | `docs/features/README.md:33`: every service records `http.server.request.duration`; every service with a gRPC port (today chatmgmt) also records `rpc.server.call.duration`. The PR body says the same. Review attempt 1 F2 is fixed | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Alexis answers D1–D4 | #48 decision comment, linked from the PR body | yes |
| 2 | Wiring and the name-pinning test, red then green; required checks green | red `23c48c4` and `0249e0c`, green `03e481a` and `8a1ad2a`; 14/14 required checks green on `8a1ad2a`; local run below | yes |
| D | Documents: `docs/features/README.md` (golden-signals row, open question 2); ADR-012 §1.3 (D2 a) | ADR-012 v1.2: `scripts/adr-amendment-check.sh origin/main HEAD` passed (1 ADR); byte-identical to its source of record (`cmp` exit 0). The only removed line is the "Every request path is instrumented" paragraph, re-added unchanged with the v1.2 sentence appended; header lines append v1.2; Changelog row added. The v1.2 text matches the code (`runtime.RPCMethod`, the `otelgrpc` format, `http.route` stays `/v1/`). README matches the code | yes |

### Tests and mutants

`go test -race -count=1 ./internal/server/ ./internal/chatmgmt/port/` in the toolbox: both `ok`.

Each test asserts what its name says: one gRPC call gives one series with `rpc.method` and `rpc.response.status_code`; a `/healthz` probe and a REST call give one series; two `Host` headers give one series named `gateway`/`8080` with count 2; a request through `ServeMuxOptions()` behind `otelhttp` carries `rpc.method="messaging.v1.ChatMgmtService/ListChats"`.

Mutants, applied to a scratch copy of the head:

| Mutant | Result |
|---|---|
| m1: drop `otelhttp.WithServerName(serverName)` (`instrument.go:47`) | killed: `TestHTTPServerAddressComesFromTheServiceNotTheClient`, 2 series (`server.address` `evil.example` with `server.port` 1234, and `other.example`), want 1 |
| m2: drop `runtime.WithMetadata(labelRPCMethod)` (`rest_options.go:23`) | killed: `TestRESTRequestsCarryTheRPCName` ("REST request has no rpc.method") and the count pin (4, want 5) |
| m3: `serverName` returns the bare name, so otelhttp takes the port from the client's `Host` again (`server.go:184`) | **survived** (F1) |
| m4: `Run` serves the bare mux (`Handler: mux`, `server.go:118`) | **survived** (F1; review attempt 1 F3, still open) |
| m5: drop the noop tracer providers and empty propagators from both libraries | **survived** (raise the bar: "metrics only" is not pinned) |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no key types in the diff; `assert.Equal` compares strings, ints and counts only |

## Findings

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | nice-to-have | The fix for review attempt 1 F1 is pinned only at `instrumentHTTP`. Nothing checks that `Run` passes a name with a port: m3 makes `serverName` drop the port, which brings the client-chosen `server.port` back, and every test passes. m4 (the wiring removed from `Run`) also survives, as in attempt 1 F3. The code is correct today | m3, m4; `internal/server/server.go:118`, `:179-185` | Add `TestServerNameIsTheServiceAndTheListenerPort`: a `127.0.0.1:0` listener, assert `serverName("svc", ln)` is `svc:<that port>`. For `Run`, the seam attempt 1 F3 proposed (a meter provider in `Params`, used when set), with one HTTP call in an existing `Run` test |
| F2 | nice-to-have | `serverName`'s error branch returns the bare name. otelhttp then takes `server.port` from `req.Host` ([server.go L373–L375](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/net/http/otelhttp/v0.70.0/instrumentation/net/http/otelhttp/internal/semconv/server.go#L373-L375)), the client-controlled path the fix exists to close. Unreachable for a TCP listener, whose `Addr()` always has a port, so not blocking | `internal/server/server.go:181-183` | Fall back to `net.JoinHostPort(name, "0")`: otelhttp parses port 0, does not consult `Host`, and omits `server.port` (`requiredHTTPPort` returns −1 for 0) |
| F3 | nice-to-have | Carried from review attempt 1 F4, not addressed: a REST request rejected inside `AnnotateIncomingContext` (an invalid `grpc-timeout` or `-bin` header) is a 400 with no `rpc.method`, so a by-method query on #60 puts it in an empty group | [context.go L146, L173](https://github.com/grpc-ecosystem/grpc-gateway/blob/v2.30.0/runtime/context.go#L146-L173) return before the annotators at L205; `internal/chatmgmt/port/rpc_method_label.go:14-26` does not mention it | One sentence in the `labelRPCMethod` comment, or a note on #60 to chart `rpc.method` absent alongside the per-method series |

No critical or important findings.

## Raise the bar (not blocking)

- **Unknown gRPC methods.** `otelgrpc` records whatever method name a caller sends. The port is cluster-internal today; before it is exposed (or if a NetworkPolicy-free cluster gains untrusted pods), add `otelgrpc.WithFilter` or a view that drops `rpc.method` values outside the registered services.
- **Pin "metrics only".** Mutant m5 shows nothing fails if the libraries fall back to the global tracer provider and propagator. A test that sends a `traceparent` header and asserts no span reaches an in-memory span recorder would pin the decision the PR body states.
- **Pin the unit** (`m.Unit == "s"`) in `histogramPoints`: #60's quantile queries assume seconds, and the unit already changed once upstream (ADR-012 v1.1 Changelog).
- **Body-size histograms.** otelhttp also records `http.server.request.body.size` and `http.server.response.body.size` with the same attributes ([server.go L265–L275](https://github.com/open-telemetry/opentelemetry-go-contrib/blob/instrumentation/net/http/otelhttp/v0.70.0/instrumentation/net/http/otelhttp/internal/semconv/server.go#L265-L275)). Name them in ADR-012 §1.3, or drop them with a view.
- **WebSocket later.** When the gateway mounts a WebSocket upgrade, a hijacked connection's whole lifetime lands in `http.server.request.duration`; exclude upgrades in the same filter as `/healthz`.
- **Drive the port test through the generated `RegisterChatMgmtServiceHandlerServer`** with a stub server, so a codegen change that moves the annotate call is caught.
- **PR body freshness.** "CI: 14/14 green on `03e481a`" names the first head; the head is `8a1ad2a`.

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code
- [ ] Head still green after this commit: the check runs on the commit that adds this file

**Verdict: pass.** No open critical or important findings. Review attempt 1 F1 (important) and F2 are fixed; F1–F3 here are nice-to-have.

## Changelog

| Date | Change |
|---|---|
| 2026-11-29 | Review attempt 2 of PR #61 against #48, on `8a1ad2a`. |
