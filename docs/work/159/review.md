---
type: review
schema_version: 1
work_item: ae-lexs/realtime-messaging-platform#159
created: 2026-12-26
attempt: 3
verdict: fail
safety: [F3, F4, Q1, Q3]
findings:
  - {id: F1, severity: important, kind: other, status: fixed}
  - {id: F2, severity: important, kind: fail-open, status: fixed}
  - {id: F3, severity: important, kind: fail-open, status: fixed}
  - {id: F4, severity: important, kind: fail-open, status: open}
  - {id: F5, severity: important, kind: claim-without-proof, status: fixed}
  - {id: F6, severity: nice-to-have, kind: other, status: open}
  - {id: F7, severity: nice-to-have, kind: docs-code-mismatch, status: open}
  - {id: F8, severity: nice-to-have, kind: docs-code-mismatch, status: open}
  - {id: F9, severity: nice-to-have, kind: test-gap, status: open}
  - {id: N1, severity: important, kind: fail-open, status: fixed}
  - {id: N2, severity: nice-to-have, kind: claim-without-proof, status: fixed}
  - {id: Q1, severity: important, kind: fail-open, status: open}
  - {id: Q2, severity: important, kind: other, status: open}
  - {id: Q3, severity: important, kind: fail-open, status: open}
  - {id: Q4, severity: nice-to-have, kind: docs-code-mismatch, status: open}
  - {id: Q5, severity: important, kind: fail-open, status: open}
  - {id: Q6, severity: nice-to-have, kind: fail-open, status: open}
  - {id: Q7, severity: nice-to-have, kind: fail-open, status: open}
  - {id: Q8, severity: nice-to-have, kind: docs-code-mismatch, status: open}
  - {id: Q9, severity: nice-to-have, kind: other, status: open}
---

# Work item 159: review against the ticket

**Spec source:** issue #159. **Diff:** PR #160, `main...55d2afe73ba77c62a1a12aa86fe7862f57a13ed0`.
**Reviewer:** Claude (fresh context), 2026-12-26, given the handed set (ticket with its comments, spec, PR body, diff, the tree at the head, check results, reviews 1 and 2) and a brief naming the failures that matter most. **Attempt:** 3

F and N ids are those of reviews 1 and 2. Q1 to Q9 are new in this review. "Run" means seen with stand-ins for gcloud, kubectl, terraform and docker; "read" means concluded from the code. Nothing was run against a real cloud.

## Step zero: grade the spec

| Check | Result |
|---|---|
| Every section present (problem, context, solution, decision, test plan, measurement plan, definition of done) | Problem, decision and definition of done are there. No separate test or measurement plan; done-when 5 and the PR body cover them |
| Decision section: every concern cited or answered by Alexis; no needs-human-approval left | Yes. Attempt 3 and "the inventory plus direct reads" are in the issue's comments, not in the spec |
| Definition of done: each item tagged and naming an artifact; Documents row present | Five checkable items; no Documents row |

**Grade:** usable with the gaps above.

## Diff stat

| Area | Files | Inside the predicted set? |
|---|---|---|
| Inventory | `scripts/env-inventory.sh`, `scripts/lib/project-assets.jq`, `scripts/lib/cluster-objects.jq`, `scripts/dev-baseline.txt` (all new) | yes |
| Teardown | `scripts/teardown.sh` | yes |
| The window's label | `scripts/deploy.sh`, `terraform/environments/dev/{main,providers,variables}.tf` | past completeness; the PR body says so and links the decision |
| Tests, build | `scripts/tests/env-inventory.test.sh` (new), `scripts/tests/tmp.test.sh`, `Makefile` | yes |

No context packet was handed over; compared with the spec and the attempt's approval.

## Red-first proof

| Red commit | Failing output | Precedes the first implementation commit? |
|---|---|---|
| `7ee16f9203ca77046bcb94d73f4d7d8a625d6643` (this attempt) | `checks/red-output.md`: 55 passed, 48 failed | not checked: the set holds no commit history |
| `dfa2a4f`, `f3a23ba` (attempts 1 and 2) | checked by review 2 | yes, by review 2 |

## Claims checked against the diff

| Claim | Where it holds | Result |
|---|---|---|
| Reads only | `scripts/env-inventory.sh` | holds (read) |
| `live` names all that isn't explained by a written reason | the two filters | does not hold: F4, Q1 |
| `live` gives the window that made each thing | `state_rows`, the registry step | does not hold: Q3 |
| What either source shows counts | `unique_by`, line 256; line 230 | the thing counts; its window may not (Q3), and a cluster found in another region is skipped (Q5) |
| A failed or partial read is exit 1 | `list`, `whole`, `ask` | holds for the reads tried; not for a wrong region (Q5) |
| Everything a window's deploy sends to the cluster is labelled | `scripts/deploy.sh:31` | holds: the real kubectl, offline, labelled 12 of 12 objects of the overlay |
| 107 cases pass | the suite, on bash 3.2 and in the toolbox (bash 5, jq 1.6) | holds |
| 50 mutations, all caught | `checks/red-output.md` lists 50 as caught | the list is as claimed, not re-run. 12 other changes are not noticed: F9 |
| The namespace is deleted only in the state's own cluster, and a failure stops the teardown | `scripts/teardown.sh:49` to `:77` | holds (run) |
| With a window, teardown first checks the window made what it deletes | `scripts/teardown.sh:44` to `:69` | not for the schema registry: Q4 |
| Filters checked on real inventory reads; the live run; the stamp surviving a failed destroy | author's statements, no public source | not checked |

## Definition of done (pre-merge items)

| # | Item | Evidence | Met? |
|---|---|---|---|
| 1 | Three read-only commands | the script | partly: `live` is not complete (F4, Q1) |
| 2 | A read that fails is an error, never an empty list | the suite and the probes | partly: Q5 |
| 3 | No project ID or number in the output | this project's are replaced | yes for this project; another project's id is printed (F8) |
| 4 | The namespace only in this environment's cluster, skipped with none in the state | `scripts/teardown.sh` | yes |
| 5 | Tests, red then green; a live run | suite, red output; the live run is the author's statement | yes; the live run could not be checked |
| D | Documents: none named | the script headers are the only documents touched; see Q8 | n/a |

## Lenses

| Lens | Hit? | Where |
|---|---|---|
| L1 Generic equality on crypto key types | no | no Go in the diff |
| L2 A PR claim without a link to its source | no | each claim has a link or a stated reason |
| L3 Reading outside the handed set | yes, listed | Read scope. The verdict stands on F4 and Q3 without those sources |
| L4 Go skill | no | no Go in the diff |
| L5 Terraform skill | no | the new `depends_on` has its reason in the comment on `terraform_data.deploy_window` (TF-DEP-2) |

## Findings

| # | Severity | Kind | Finding | Evidence | Disposition |
|---|---|---|---|---|---|
| F1 | important | other | A teardown that died inside the destroy can't be finished | `scripts/teardown.sh:39` | fixed |
| F2 | important | fail-open | "API off" about another project counts as "holds nothing" | `scripts/env-inventory.sh:124` | fixed |
| F3 | important | fail-open | An incomplete GKE cluster list is read as complete | `scripts/env-inventory.sh:135`; `scripts/teardown.sh:54` | fixed |
| F4 | important | fail-open | `live` still leaves out cluster objects written by a tool it doesn't know | `scripts/lib/cluster-objects.jq:15`, `:21`, `:24` to `:29`, `:35`, `:36` | open, narrower |
| F5 | important | claim-without-proof | The lock rule is not in its source | script header, line 30 | fixed |
| F6 | nice-to-have | other | Failures of the namespace step that running it again doesn't clear | `scripts/teardown.sh:37` | open |
| F7 | nice-to-have | docs-code-mismatch | The header promises more than `remaining` lists | `scripts/env-inventory.sh:27` | open, narrower |
| F8 | nice-to-have | docs-code-mismatch | Another project's id is printed, and not which resource it goes with | `scripts/env-inventory.sh:106` | open |
| F9 | nice-to-have | test-gap | Changes that break the reads still pass every case | `scripts/tests/env-inventory.test.sh` | open |
| N1 | important | fail-open | `remaining` reads a refused or partial compute or repository list as empty | `scripts/env-inventory.sh:81`, `:136` | fixed |
| N2 | nice-to-have | claim-without-proof | The partial-list cases used GKE's warning for every list | `scripts/tests/env-inventory.test.sh` | fixed |
| Q1 | important | fail-open | What somebody puts inside a resource of the state is destroyed unnamed; Kafka topics are neither read nor disclosed | `scripts/lib/project-assets.jq:84`; `scripts/env-inventory.sh:152` | open, new |
| Q2 | important | other | `live` names every PodMetrics and NodeMetrics, with no window, so an unattended teardown would always refuse | `scripts/lib/cluster-objects.jq:14`, `:28` | open, new |
| Q3 | important | fail-open | The window's label is given to things the window didn't make: a registry it found, a resource re-made under the state's name, a late inventory entry | `scripts/env-inventory.sh:118`, `:249`, `:256` | open, new |
| Q4 | nice-to-have | docs-code-mismatch | A window's teardown deletes the schema registry unchecked, with an empty state too | `scripts/teardown.sh:81`, header `:10` | open, new |
| Q5 | important | fail-open | With a REGION other than the cluster's, `live` skips the whole cluster and exits 0 | `scripts/env-inventory.sh:226` to `:230` | open, new |
| Q6 | nice-to-have | fail-open | Look-alikes hidden by a name, a label or a description alone | `scripts/lib/project-assets.jq:55`, `:60`, `:66` | open, new |
| Q7 | nice-to-have | fail-open | A child of a named asset is dropped even when its window differs; two baseline lines cover all that is under them | `scripts/lib/project-assets.jq:88`; `scripts/dev-baseline.txt:22`, `:26` | open, new |
| Q8 | nice-to-have | docs-code-mismatch | Two texts say `remaining` prints nothing when all is gone; it prints the project line | `scripts/env-inventory.sh:26`; `scripts/teardown.sh:104` | open, new |
| Q9 | nice-to-have | other | A window's deploy labels a namespace or object it only found in its cluster | `scripts/deploy.sh:105` to `:127` | open, new |

### Fixed on this head

- **F1, F2, F3, F5.** The suite's cases for them pass, and the code still does what review 2 checked.
- **N1 (run).** A refused disk list gives `remaining` exit 1 and no output, and the suite shows every compute list is told not to turn failures into warnings. "Some requests did not succeed." and "Failed to list repositories" both give exit 1. That gcloud honours the setting was read in review 2, not run.
- **N2.** Each stand-in now prints its own command's words, and the registry list has a partial case.

### F4. `live` still leaves out objects in the cluster

Review 2's example is fixed (run): a Gateway and an HTTPRoute are named with window `-`, whether `kubectl` or an unknown tool wrote them. So are a ManagedCertificate and an unlisted kind in the `messaging` namespace.

An object whose writer isn't on the short list of a person's tools (`kubectl-*`, `helm`, `terraform`) can still be hidden by other rules. For each of these, alone, `live` printed **nothing** and exited 0 (run):

- **Cluster-wide objects of Google's groups:** a ComputeClass, a ClusterPodMonitoring and a CiliumClusterwideNetworkPolicy written by `GoogleCloudConsole`, `k9s` or `python-requests`. With `kubectl-create` all three are named. The suite expects the ComputeClass to be hidden.
- **A writer whose name starts like GKE's:** a ConfigMap in `messaging` written by `gke-sync` or `gcp-sync`. By `my-tool` it is named.
- **An object owned by a hidden one:** review 2's last bullet, unchanged; `$here` still holds the hidden objects.
- **An object carrying a GKE label** (`components.gke.io/component-name`), a GatewayClass named `gke-*`, a definition ending `x-k8s.io`, an edited `default` ServiceAccount.
- **Anything in `kube-system`.** The comment says Autopilot refuses a user's writes there, so this one is unlikely.

The file's header says "What this can't place is named too". These are not. The teardown destroys them, so the guard of ai-software-factory#24 D1 is got around: still a safety finding. What is lost is configuration.

Fix: hide by an exact writer list only, and name an object of a Google group, or one with an unknown writer, otherwise. Build `$here` from objects that are printed or owned by one.

### Q1. What somebody puts inside a resource of the state

`project-assets.jq` drops every asset whose path is under a resource of the state. The PR body discloses this for an image, an account's key and a secret's version. A key made by hand on the state's service account gives no line (run).

**Kafka topics are not disclosed, and neither source can show them.** The inventory's list of kinds has only `Cluster` and `ConnectCluster` for Managed Kafka (documentation), and `live` asks for clusters, not topics (read). If the inventory did return one, the filter would drop it (run, with a made-up asset). The Terraform module says topics are "deliberately absent", so any topic there was made by something other than this deploy. A teardown destroys it with its messages, unnamed. That is data loss and gets around the guard: safety.

Fix: list the topics of the state's cluster, and name each. For images, keys and secret versions, either name those the deploy didn't make or have Alexis accept the disclosed gap.

### Q2. PodMetrics and NodeMetrics

`live` asks for every kind the cluster can list. Where metrics-server runs, that includes `pods.metrics.k8s.io` and `nodes.metrics.k8s.io`: computed answers, one per running pod and node, with no writer and no owner that the filter could use. The filter names each with `-` (run, with such objects). They never carry the window, and their names change with the pods, so a caller that needs every line recorded and labelled refuses each time a deployment is running. The environment then stays up and bills.

It fails closed, so it isn't safety; but it defeats what the script is for. Not confirmed on the real cluster: the PR body says GKE's writes in kinds the inventory doesn't list have not been seen. Fix: leave out the group `metrics.k8s.io` by name, with a case.

### Q3. The window's label on something it didn't make

- **The schema registry.** Any registry named `messaging_dev` gets the Kafka cluster's window (run). `schema.sh create` keeps a registry it finds, and `schema.sh delete` ignores a failed delete (read). So one left from before, or made by somebody, is reported as the window's, and `expected` lists that name. The teardown deletes it.
- **A resource re-made under the state's name.** The state says window W; the Redis API, read in the same run, shows an instance of that name with another label and no window. `live` prints only the state's line, with W (run). The two are never compared, for any kind.
- **A late inventory entry.** For a disk the inventory shows with W and its own API shows with no label, `live` prints W (run): `unique_by` keeps the inventory's copy, the late one. In the reverse case it prints `-`.

The first two end in the destruction of something the window didn't make: safety. Fix: when two sources give different windows, print `-`; compare the state's windows with the direct reads; name the registry with a window only if this window's deploy recorded creating it.

### Q4. The registry in a window's teardown

The header says a teardown with `DEPLOY_WINDOW` "first checks that the window made what it is about to delete". With an empty state it exits 0 having called `schema-registries delete messaging_dev` (run). Nothing checks the registry in any case. Nice-to-have because `live` prints such a registry with `-` when the state has no Kafka cluster, so the caller stops first; the script's own promise is still wrong.

### Q5. A REGION that isn't the cluster's

The path to look a cluster up is built from `REGION`, not from the state's location. With `REGION=europe-west1`, a cluster in `us-central1` and a hand-made Gateway in it, `live` exits 0, and the Gateway, the namespace and every other `k8s/` line are missing (run). The cluster was in the state and in GKE's own list; the script took the mismatch for "gone". This is "can't tell" read as "nothing there". Not safety: a window's teardown with the same region should fail at `describe` (read). Fix: take the location from the state, and treat a same-named cluster elsewhere as an error.

### Q6. Look-alikes

Each printed nothing (run):

- a disk and a VM labelled `goog-k8s-cluster-name: dev-gke`. The rule compares the name, which is the same in every deploy, so a disk an earlier cluster left is taken for this one's. `remaining` does show the disk;
- a route somebody named `default-route-mine` in the state's network;
- an address whose description ends in the Kafka cluster's domain.

By reading, a teardown doesn't destroy the disk, VM or address, so this is silence, not loss.

### Q7. Lines that cover more than themselves

- A database labelled for nobody's window, under a named SQL instance that carries W: only the instance is printed, with W (run).
- `_Trace/*` hides a dataset somebody adds, and the reader account's `/*` hides a second key (run). The first comment there says "with its key". A bucket whose name only starts like the state's is named (run).

### Q8. "No output"

`remaining` always prints the `project` line, as the issue's comment of 2026-12-26 asked. The header still says "No output and exit 0: nothing of the deploy is left", and the teardown ends with "(no output)". A person following either would think something is left.

### Q9. A deploy over what it finds

A window's deploy refuses a state that isn't its own (run, in the suite). Inside its own cluster, `kubectl apply` puts the label on a `messaging` namespace or a same-named object that somebody made between two runs (read). It needs a window's deploy to be resumed.

### Open from before

- **F6.** An address no longer allowed, and a cluster with no endpoint, still stop every run. The PR body no longer says a person has to act, and the script says only that it "can run again".
- **F7.** A registry with another id is now listed. "Nothing of the deploy is left" still holds only for the kinds asked for: networks, accounts, the dashboard and the budget outside the state aren't read.
- **F8.** Unchanged: `project other:<id>` prints another project's id and not its resource. Documented; for Alexis to accept or change.
- **F9.** Each of these, alone, still gives 107 passed: the region dropped from the Redis, Kafka or registry list; a wrong cluster name for `get-credentials`, in either script; a wrong name for `describe`; `--project` dropped from the teardown's cluster list; `project_id` dropped from the plan; `prefix=dev` dropped from the inventory's init; the "API off" pattern widened to `disabled`; a system-namespace pattern that hides `messaging-*`; `-T` and `IN_TOOLBOX=1` dropped. New: `schema.sh delete` changed to `create` in the teardown.

### What `live` prints for each attempt to get past it

| Attempt | `live` |
|---|---|
| Gateway and HTTPRoute in the cluster, any writer | named, `-` |
| An unlisted kind in `messaging`, unknown tool | named, `-` |
| Gateway or database in the project | named, `-` (suite) |
| Cluster-wide Google-group object, unknown tool | nothing (F4) |
| Look-alike disk, VM, route, address | nothing (Q6) |
| Key under the state's account | nothing (Q1, disclosed) |
| Kafka topic | nothing (Q1) |
| Thing under a `/*` baseline line | nothing (Q7) |
| Stranger's cluster, in the inventory only | named, `-` |
| Inventory says W, the API says none | named, W (Q3) |
| Object copied together with its label | named, W: a label can't tell; the caller's record can |

### Deploy and teardown by hand, and `main`

- By hand, a deploy adds no label and pipes through `cat`; the only new thing is an empty stamp in the state (run in the suite; the stamp with the real Terraform, offline). A hand deploy over a window's environment clears the window, so the unattended teardown then refuses (read).
- By hand, a teardown asks for no window and destroys what is in the state, as on `main` (run). It now stops where `main` went on: a failed namespace delete, or a cluster list that fails or is incomplete. The PR body discloses the first, with a reason that holds.
- **Never worse than `main`: it isn't.** `main` has no `live`, no window and no check before the destroy; no case that `main` refuses is let through.
- **Private data:** none in the diff. The numbers and the address are stand-ins (a documentation address, and a project number quoted in earlier reviews); the baseline uses placeholders.

## Read scope

| Source | Why read | Relied on (finding or verdict) |
|---|---|---|
| Google Cloud documentation, [supported asset types](https://docs.cloud.google.com/asset-inventory/docs/supported-asset-types) (first two thirds of the page) | whether the inventory lists Kafka topics | Q1, for topics |
| metrics-server source, [`pkg/api/pod.go`](https://github.com/kubernetes-sigs/metrics-server/blob/master/pkg/api/pod.go) | whether PodMetrics can be listed | Q2 |

The verdict doesn't rest on either: F4 and Q3 need only the handed set.

## Raise the bar (not blocking)

- `teardown.sh` takes an empty cluster list with an unknown warning as "the cluster is gone" and runs the destroy (run). Read stderr apart, and refuse a warning it doesn't know.
- `kubectl get` with no items at all, or a cluster list that prints nothing, still reads as "holds nothing" with exit 0 (run). Every cluster has a `kube-system` namespace; ask for it, as the script does for the project in the inventory.
- An empty answer with exit 0 from `terraform show -json` reads as an empty state (run); `remaining` then lists only what the APIs show.
- Give the namespace delete a `--timeout`.

## Gate

- [ ] `review.md` committed on the PR head
- [ ] No open critical or important findings: F4, Q1, Q2, Q3 and Q5 are open
- [x] Every document in the definition of done updated and matching the code (none named)
- [ ] Head still green after this commit

## Changelog

| Date | Change |
|---|---|
| 2026-12-26 | Review attempt 3 of PR #160 against #159. |
