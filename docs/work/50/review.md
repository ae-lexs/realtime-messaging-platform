---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#50
created: 2026-11-29
---

# Work item 50: review attempt 1 on 4db6d01

**Spec source:** the spec (issue #50 and its decision comments). **Diff:** PR #58, `main...4db6d01` (base `582fac9`).
**Reviewer:** Claude (factory review stage), 2026-11-29, context given: the spec, Alexis's D1 answer, the diff, the PR body, and a read-only checkout of the head. **Attempt:** 1

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Present. Each claim in Context names a line in the repo or in Go's source at `go1.26.5` |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | D1 was `needs-human-approval` when the spec was written. Alexis answered on #50 (2026-11-29): D1 = a, `(*rsa.PrivateKey).Equal`, proven with 1,000 runs per test before and after. Nothing is left open |
| Definition of done: each item tagged and naming an artifact; Documents row present | Yes: items 1 to 3 are pre-merge and each names an artifact. Row D says "none", with a reason |

**Grade:** usable as is. One baseline is stale but harmless: the measurement plan's red baseline ("4 + 7 + 8") is the context run, and the PR's own red run measured 9, 7 and 8. Both are draws from the same rate of about 0.4 to 0.9 % (see Red-first proof).

## Diff stat

`git diff --stat 582fac9 4db6d01`: 3 files, +16 / −3, one commit (`4db6d01`).

| Area | Files | Inside the predicted set? |
|---|---|---|
| Test | `internal/auth/remote_keys_test.go` (3 assertions, 1 comment) | yes (context P4) |
| Evidence | `docs/work/50/red-1.log`, `docs/work/50/green-1.log` | yes (definition of done item 2) |
| Production code, shared scripts, CI | none | yes |

## Red-first proof

The red is `main` @ `582fac9` itself, unchanged, as the spec says ("the red is the 1,000-run failure counts on `main`"). A flake has no failing commit to write, so a count stands in for one.

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `582fac9` (main, unchanged) | `docs/work/50/red-1.log`: RefreshPicksUpARotation 9/1000 at L256, LoadsTheActiveKey 7/1000 at L112, KeepsKeysWhenRefreshFails 8/1000 at L292 | yes: measured on the base before `4db6d01` |

The logs match the PR body's table row for row: red 9, 7 and 8, each at the line the body names; green 0, 0 and 0. Both logs record `go1.26.5 linux/arm64`.

**Re-run by the reviewer** in the toolbox container (`go version go1.26.5 linux/arm64`), one test per `go test -count=300 -v -run '^<Test>$' ./internal/auth/`:

| Test | `582fac9` version of the file | `4db6d01` |
|---|---|---|
| `TestRemoteKeyStoreRefreshPicksUpARotation` | 0/300 | 0/300 |
| `TestRemoteKeyStoreLoadsTheActiveKey` | 2/300, at L112 | 0/300 |
| `TestRemoteKeyStoreKeepsKeysWhenRefreshFails` | 1/300, at L292 | 0/300 |

The base still fails at about the rate in the logs (3 in 900, against 24 in 3,000 in `red-1.log`). The head had 0 failures in 900.

**Mutants** (a scratch copy of the head, run 5 times each): the head's Equal assertions were changed to check the wrong key. L259 became `first.Equal(signing)`, and L112 and L295 became `generateTestKey(t).Equal(signing)`. Each failed 5 of 5 times at its own line, with `Error: Should be true` and `Messages: signing key is not key-2` (or `key-active`). The new assertions are not vacuous.

## Claims checked against the diff

| Ticket claim | Where it holds | Result |
|---|---|---|
| The three sites compare private keys with `(*rsa.PrivateKey).Equal` (D1 a) | `internal/auth/remote_keys_test.go:112`, `:259`, `:295` at `4db6d01` (`active`, `second` and `key` `.Equal(signing)`) | holds |
| `Equal` compares the key material the old assertion meant to compare | [`crypto/rsa/rsa.go` L126–145 at go1.26.5](https://github.com/golang/go/blob/go1.26.5/src/crypto/rsa/rsa.go#L126-L145): a type assertion to `*PrivateKey`, then `PublicKey.Equal` (`N` and `E`, [L83–89](https://github.com/golang/go/blob/go1.26.5/src/crypto/rsa/rsa.go#L83-L89)), then `D` and every prime, in constant time. `Precomputed` (where `fips` lives, [L219](https://github.com/golang/go/blob/go1.26.5/src/crypto/rsa/rsa.go#L219)) is derived from those fields, so leaving it out loses no identity | holds |
| The failure messages identify the key | the messages name the expected key ID: "signing key is not key-2" and "signing key is not key-active". The mutant output above shows them | holds |
| The cause is leading-zero `dP` or `dQ` byte slices in the hidden FIPS key, not a race | [`crypto/internal/fips140/rsa/rsa.go` L34–37 at go1.26.5](https://github.com/golang/go/blob/go1.26.5/src/crypto/internal/fips140/rsa/rsa.go#L34-L37): `dP` and `dQ` are `[]byte`, big-endian. In the tests, nothing starts the store's refresh loop (`Run`), and the base failed in the reviewer's run without `-race`. Neither the reviewer nor the PR re-captured the leading-zero diff dump itself; #50's context run did (`dQ` of len 128 starting `00 15 44 …` against len 127 starting `15 44 …`) | holds |
| Test-only; no production code | the diff stat above | holds |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Alexis answers D1 on #50 | the D1 answer comment on #50 (2026-11-29), linked from the PR #58 body | yes |
| 2 | Red count recorded before the change; green 0/3000 after | `docs/work/50/red-1.log` (24/3000), `docs/work/50/green-1.log` (0/3000) | yes |
| 3 | Required checks green on the PR head | 14 of 14 required checks green on `4db6d01`, read at 21:16:32Z | yes |
| D | Documents: none | The diff changes no document, and none describes how tests compare keys | yes |

## Lenses

L1 was applied to the diff, to the rest of `internal/auth/remote_keys_test.go`, and to every `internal/auth/*_test.go` (a grep for `assert.Equal`, `require.Equal`, `reflect.DeepEqual`, `cmp.Equal` and `==` on key values).

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | **diff: no.** All three `*rsa.PrivateKey` comparisons use `Equal`. **Package: one hit by the letter, not a defect (F1).** | `internal/auth/keys_test.go:20` compares `*rsa.PrivateKey` with `assert.Equal(t, key, pk)`. It is correct today, because `StaticKeyStore.SigningKey` returns the same pointer it was given (`internal/auth/keys.go:41-49`), and `reflect.DeepEqual` returns true for identical pointers. `*rsa.PublicKey` is compared with `assert.Equal` at `remote_keys_test.go:116`, `:231`, `:263`, `:299` and `keys_test.go:27`, `:41`. That type is outside L1's named set: it has only `N *big.Int` and `E int` ([L68–71](https://github.com/golang/go/blob/go1.26.5/src/crypto/rsa/rsa.go#L68-L71)), with no hidden state, and normalised `big.Int` values compare equal. They passed 0 failures in the head's 900 runs. No `ecdsa`, `ecdh` or `ed25519` keys appear in these tests |

## Findings

No critical or important findings.

| # | Severity | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | nice-to-have | `internal/auth/keys_test.go:20` uses `assert.Equal` on an `*rsa.PrivateKey`. It is correct only because the store returns the same pointer. If `StaticKeyStore` ever copies or re-parses the key, it becomes the #50 flake. It is outside this PR's scope: the context for #50 classed it "not affected" and P4 limits the change to `remote_keys_test.go`. | the Lenses row | Fix in a follow-up: `assert.True(t, key.Equal(pk), "signing key is not test-key-001")`, or `assert.Same(t, key, pk)` if identity is the claim |
| F2 | nice-to-have | The PR body's Fix bullet cites the assertions as L112, L256 and L292. Those are the `582fac9` line numbers. On the head, the new comment moves two of them to L259 and L295, and L256 is now a comment line. | PR #58 body; `remote_keys_test.go` at `4db6d01` | Say "L112, L256, L292 on `main`", or cite the head lines |
| F3 | nice-to-have | The heading of `docs/work/50/green-1.log` names the branch (`work/50`), not the commit it measured. | `docs/work/50/green-1.log:1` | Next time, name the tree, e.g. "working tree committed as `<sha>`", or re-run on the commit. This review's 0/900 re-run on `4db6d01` stands in for it here |

## Raise the bar (not blocking)

- Use `PublicKey.Equal` for the `*rsa.PublicKey` assertions too (`remote_keys_test.go:116`, `:231`, `:263`, `:299`; `keys_test.go:27`, `:41`). One idiom for every key type means a reader never has to know which types hide state.
- Promote L1 to the `ruleguard` check that its promotion note describes. With seven of the package's ten key comparisons still on `assert.Equal`, a lint check would hold the line better than review.
- The red logs record failure lines but not the diff that testify printed. Keeping one failing dump (the `dQ` length mismatch) in `red-1.log` would put the causal evidence in the repo, not only in the issue thread.

## Mechanical checks

| Check | Result |
|---|---|
| `scripts/adr-amendment-check.sh origin/main HEAD` (`origin/main` = `582fac9`) | "no ADR changed between origin/main and HEAD", exit 0 |
| Public-artifact check on the PR body, the #50 comments and this review | clean |
| Scope: no production code, shared scripts or CI | holds (Diff stat) |

## Gate

- [ ] `review.md` committed on the PR head
- [x] No open critical or important findings
- [x] Every document in the definition of done updated and matching the code (none required)
- [ ] Head still green after this commit: to be read after `review.md` is committed

**Verdict: pass.**

## References

- Issue #50 and its D1 answer comment; PR #58; commits `582fac9` and `4db6d01`.
- Go `crypto/rsa` at go1.26.5: <https://github.com/golang/go/blob/go1.26.5/src/crypto/rsa/rsa.go>
- Go `crypto/internal/fips140/rsa` at go1.26.5: <https://github.com/golang/go/blob/go1.26.5/src/crypto/internal/fips140/rsa/rsa.go>
- testify `ObjectsAreEqual`: <https://github.com/stretchr/testify/blob/master/assert/assertions.go>

## Changelog

| Date | Change |
|---|---|
| 2026-11-29 | Review attempt 1 of PR #58 against #50, on `4db6d01`. Verdict: pass. |
