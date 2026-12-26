#!/usr/bin/env bash
# Tests for scripts/env-inventory.sh and for the namespace step of
# scripts/teardown.sh (#159). Offline: stand-ins for terraform, gcloud, kubectl
# and docker on PATH. The inventory runs with IN_TOOLBOX=1, as it does inside
# the container; jq is the real one.
# Usage: scripts/tests/env-inventory.test.sh (run by the repo's make target for script tests)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/../lib/tmp.sh" || exit 2
tmp_dir T
trap 'rm -rf "${T}"' EXIT
command -v jq >/dev/null || { echo "FAIL: jq is needed" >&2; exit 1; }
mkdir -p "${T}/bin" "${T}/d" || exit 2
stub() { cat >"${T}/bin/$1" && chmod +x "${T}/bin/$1"; }

# Each stand-in answers from files in ${D}: NAME.out, and NAME.fail (its text on
# stderr, exit 1), and NAME.warn (stderr, exit 0). A call it doesn't know fails,
# so a new one can't pass unseen; so does a gcloud call with no --project, and a
# kubectl read that isn't of every namespace.
stub answer <<'STUB'
#!/usr/bin/env bash
if [[ -f "${D}/$1.fail" ]]; then cat "${D}/$1.fail" >&2; exit 1; fi
[[ -f "${D}/$1.out" ]] || { echo "stub: no answer for $1" >&2; exit 1; }
if [[ -f "${D}/$1.warn" ]]; then cat "${D}/$1.warn" >&2; fi
cat "${D}/$1.out"
STUB
stub terraform <<'STUB'
#!/usr/bin/env bash
case "$*" in
  *" init "*) exec answer tf-init ;;
  *" plan "*) exec answer tf-plan ;;
  *" show -json") exec answer tf-state ;;
  *" show -json "*) exec answer tf-planned ;;
esac
echo "stub terraform: $*" >&2; exit 97
STUB
stub gcloud <<'STUB'
#!/usr/bin/env bash
case "$* " in
  "projects describe my-proj "*) exec answer number ;;
  *" --project=my-proj "*|*" --project my-proj "*) ;;
  *) echo "stub gcloud: no --project: $*" >&2; exit 97 ;;
esac
case "$*" in
  "container clusters get-credentials"*) exec answer credentials ;;
  *schema-registries*list*) exec answer registries ;;
  *" list "*) a="$*"; k="${a%% list *}"; exec answer "list-${k// /-}" ;;
esac
echo "stub gcloud: $*" >&2; exit 97
STUB
stub kubectl <<'STUB'
#!/usr/bin/env bash
case "$1" in kustomize) exec answer kustomize ;; get)
  [[ " $* " == *" -A "* ]] || { echo "stub kubectl: not every namespace: $*" >&2; exit 97; }
  echo "$2" >"${D}/kinds"; echo "${KUBECONFIG:-none}" >"${D}/kubeconfig"; exec answer objects ;; esac
echo "stub kubectl: $*" >&2; exit 97
STUB

export D="${T}/d"
KINDS="container-clusters managed-kafka-clusters redis-instances compute-instances compute-disks compute-addresses compute-forwarding-rules compute-routers artifacts-repositories firestore-databases secrets"
fresh() { # an empty environment
  local k
  rm -f "${T}"/d/*
  : >"${D}/tf-init.out"; : >"${D}/tf-plan.out"; : >"${D}/credentials.out"; : >"${D}/registries.out"
  echo 123456789012 >"${D}/number.out"; echo '{"format_version":"1.0"}' >"${D}/tf-state.out"
  for k in ${KINDS}; do : >"${D}/list-${k}.out"; done
}
state() { # one deployed environment: a cluster, a module resource holding the ids, a data source
  cat >"${D}/tf-state.out" <<'J'
{"values":{"root_module":{"resources":[{"address":"data.google_project.this","mode":"data","type":"google_project","values":{"project":"other"}}],
 "child_modules":[{"resources":[{"address":"module.gke.google_container_cluster.main","mode":"managed","type":"google_container_cluster","values":{"name":"dev-gke","project":"my-proj"}}],
  "child_modules":[{"resources":[{"address":"module.a.module.b.google_x.y[\"sa@my-proj.iam\"]","mode":"managed","type":"google_x","values":{"project":"projects/123456789012"}}]}]}]}}}
J
  cat >"${D}/objects.out" <<'J'
{"items":[{"kind":"Namespace","metadata":{"name":"messaging"}},{"kind":"Namespace","metadata":{"name":"kube-system"}},{"kind":"Namespace","metadata":{"name":"default"}},
 {"kind":"Deployment","metadata":{"name":"gateway","namespace":"messaging","uid":"d1"}},{"kind":"ReplicaSet","metadata":{"name":"gateway-r","namespace":"messaging","uid":"r1","ownerReferences":[{"kind":"Deployment","uid":"d1"}]}},
 {"kind":"Pod","metadata":{"name":"gateway-1","namespace":"messaging","uid":"p1","ownerReferences":[{"kind":"ReplicaSet","uid":"r1"}]}},
 {"kind":"Service","metadata":{"name":"kubernetes","namespace":"default"}},{"kind":"ConfigMap","metadata":{"name":"kube-root-ca.crt","namespace":"messaging"}},
 {"kind":"Deployment","metadata":{"name":"dns","namespace":"kube-system"}},{"kind":"Pod","metadata":{"name":"probe","namespace":"default"}}]}
J
  echo dev-gke >"${D}/list-container-clusters.out"
  echo "projects/my-proj/locations/r/schemaRegistries/messaging_dev" >"${D}/registries.out"
}
inv() { out="$(cd "${HERE}/.." && PATH="${T}/bin:${PATH}" IN_TOOLBOX=1 PROJECT_ID=my-proj BILLING_ACCOUNT_ID=b bash "${HERE}/env-inventory.sh" "$@" 2>"${T}/err")"; rc=$?; }

pass=0; fail=0
is() { # name got want
  if [[ "$2" == "$3" ]]; then pass=$((pass + 1)); echo "PASS $1"; else fail=$((fail + 1)); printf 'FAIL %s\n  got  [%s]\n  want [%s]\n  err  [%s]\n' "$1" "$2" "$3" "$(tail -2 "${T}/err" 2>/dev/null)"; fi
}
t=$'\t'

fresh; inv live
is "live, nothing deployed: the project and no resource" "${rc}|${out}" "0|project${t}PROJECT_ID"
state; inv live
is "live: state, cluster and registry; no system object, no owned pod, no data source; ids replaced" "${rc}|${out}" "0|project${t}PROJECT_ID
resource${t}gcp/schema-registry/messaging_dev
resource${t}k8s/-/Namespace/messaging
resource${t}k8s/default/Pod/probe
resource${t}k8s/messaging/Deployment/gateway
resource${t}tf/module.a.module.b.google_x.y[\"sa@PROJECT_ID.iam\"]
resource${t}tf/module.gke.google_container_cluster.main"
case "$(cat "${D}/kubeconfig")" in */kube-dev-gke) k=own ;; *) k="$(cat "${D}/kubeconfig")" ;; esac
is "live: kubectl runs on a config of its own, for the state's cluster" "${k}" own
for k in replicasets persistentvolumes horizontalpodautoscalers roles rolebindings networkpolicies poddisruptionbudgets customresourcedefinitions namespaces pods persistentvolumeclaims; do
  is "live: it asks for ${k}" "$(tr , '\n' <"${D}/kinds" | grep -cE "^${k}(\.|\$)")" 1
done
cat >"${D}/objects.out" <<'J'
{"items":[{"kind":"ReplicaSet","metadata":{"name":"by-hand","namespace":"default","uid":"r2"}},{"kind":"Pod","metadata":{"name":"by-hand-1","namespace":"default","ownerReferences":[{"kind":"ReplicaSet","uid":"r2"}]}},
 {"kind":"Pod","metadata":{"name":"custom-1","namespace":"default","ownerReferences":[{"kind":"Widget","uid":"w9"}]}},
 {"kind":"Pod","metadata":{"name":"x","namespace":"gke-of-someone"}},{"kind":"Pod","metadata":{"name":"x","namespace":"kube-of-someone"}},{"kind":"Pod","metadata":{"name":"x","namespace":"gke-managed-cim"}},{"kind":"Pod","metadata":{"name":"x","namespace":"gmp-system"}},
 {"kind":"CustomResourceDefinition","metadata":{"name":"podmonitorings.monitoring.googleapis.com"}},{"kind":"CustomResourceDefinition","metadata":{"name":"widgets.example.com"}},{"kind":"PersistentVolume","metadata":{"name":"pv-1"}}]}
J
inv live
is "live: made by hand, owned by something not listed, a namespace that only looks like the system's: all named" "${rc}|$(grep -o 'k8s/.*' <<<"${out}" | tr '\n' ' ')" "0|k8s/-/CustomResourceDefinition/widgets.example.com k8s/-/PersistentVolume/pv-1 k8s/default/Pod/custom-1 k8s/default/ReplicaSet/by-hand k8s/gke-of-someone/Pod/x k8s/kube-of-someone/Pod/x "
fresh; state; : >"${D}/list-container-clusters.out"; echo gone >"${D}/credentials.fail"; inv live
is "live: a cluster in the state and not in the project holds nothing" "${rc}|$(grep -c k8s/ <<<"${out}")" "0|0"
fresh; state; echo "ERROR: denied" >"${D}/list-container-clusters.fail"; inv live
is "live: clusters can't be listed: exit 1, nothing printed" "${rc}|${out}" "1|"
part="WARNING: The following zones did not respond: us-central1-a. List results may be incomplete."
fresh; state; : >"${D}/list-container-clusters.out"; echo "${part}" >"${D}/list-container-clusters.warn"; inv live
is "live: a cluster list with a zone missing: exit 1, nothing printed" "${rc}|${out}" "1|"
fresh; state; echo "WARNING: something else" >"${D}/list-container-clusters.warn"; inv live
is "live: another warning doesn't stop it" "${rc}|$(grep -c k8s/ <<<"${out}")" "0|3"
fresh; state
sed 's/"project":"my-proj"/"project":"prod-proj"/' "${D}/tf-state.out" >"${D}/x" && mv "${D}/x" "${D}/tf-state.out"; inv live
is "live: a resource of another project is named as such" "$(grep -c "^project${t}other:prod-proj$" <<<"${out}")" 1
for f in tf-init tf-state credentials objects registries number; do
  fresh; state; echo "Error: boom ${f}" >"${D}/${f}.fail"; inv live
  is "live: ${f} can't be read: exit 1, nothing printed, the reason" "${rc}|${out}|$(grep -c '^env-inventory: ' "${T}/err")" "1||1"
done

fresh; inv remaining
is "remaining: nothing left: no output, exit 0" "${rc}|${out}" "0|"
echo "projects/my-proj/disks/pvc-1" >"${D}/list-compute-disks.out"; state; inv remaining
is "remaining: a disk, the state and the registry are named" "${rc}|${out}" "0|resource${t}gcp/disk/pvc-1
resource${t}gcp/gke-cluster/dev-gke
resource${t}gcp/schema-registry/messaging_dev
resource${t}tf/module.a.module.b.google_x.y[\"sa@PROJECT_ID.iam\"]
resource${t}tf/module.gke.google_container_cluster.main"
for k in ${KINDS}; do
  fresh; echo "ERROR: denied" >"${D}/list-${k}.fail"; inv remaining
  is "remaining: ${k} can't be listed: exit 1, never empty" "${rc}|${out}" "1|"
done
for k in ${KINDS}; do
  fresh; echo "${part}" >"${D}/list-${k}.warn"; inv remaining
  is "remaining: ${k} listed in part: exit 1, never empty" "${rc}|${out}" "1|"
done
off() { echo "ERROR: (gcloud) PERMISSION_DENIED: Cloud Memorystore for Redis API has not been used in project $1 before or it is disabled. reason: SERVICE_DISABLED consumer: projects/$1" >"${D}/$2.fail"; }
for p in my-proj 123456789012; do
  fresh; off "${p}" list-redis-instances; inv remaining
  is "remaining: a service whose API is off in this project (${p}) holds nothing" "${rc}|${out}" "0|"
done
for p in 764086051850 my-proj-2 other-my-proj 1123456789012; do
  fresh; off "${p}" list-redis-instances; inv remaining
  is "remaining: the API is off in another project (${p}): exit 1, never empty" "${rc}|${out}" "1|"
  fresh; state; off "${p}" registries; inv live
  is "live: the registry's API is off in another project (${p}): exit 1" "${rc}|${out}" "1|"
done
fresh; echo "ERROR: (gcloud) SERVICE_DISABLED" >"${D}/list-redis-instances.fail"; inv remaining
is "remaining: an API is off and the error names no project: exit 1" "${rc}|${out}" "1|"
fresh; echo "ERROR: permission denied on projects/my-proj" >"${D}/list-redis-instances.fail"; inv remaining
is "remaining: another error that names this project: exit 1" "${rc}|${out}" "1|"

fresh
echo '{"resource_changes":[{"address":"module.a.google_x.y","mode":"managed","change":{"actions":["create"],"after":{"project":"my-proj"}}},{"address":"module.a.google_x.kept","mode":"managed","change":{"actions":["no-op"],"after":{}}},{"address":"data.google_project.this","mode":"data","change":{"actions":["read"],"after":{}}}]}' >"${D}/tf-planned.out"
printf 'apiVersion: v1\nkind: Namespace\nmetadata:\n  name: messaging\n---\napiVersion: apps/v1\nkind: Deployment\nmetadata:\n  labels:\n    name: wrong\n  name: gateway\n  namespace: messaging\nspec:\n  template:\n    metadata:\n      name: wrong\n' >"${D}/kustomize.out"
inv expected
is "expected: what the plan creates, the manifests, the secret and the registry" "${rc}|${out}" "0|project${t}PROJECT_ID
resource${t}gcp/schema-registry/messaging_dev
resource${t}k8s/-/Namespace/messaging
resource${t}k8s/messaging/Deployment/gateway
resource${t}k8s/messaging/Secret/redis-auth
resource${t}tf/module.a.google_x.y"
echo "Error: no plan" >"${D}/tf-plan.fail"; inv expected
is "expected: a plan that fails: exit 1, nothing printed" "${rc}|${out}" "1|"
inv nope; is "an unknown command: usage" "${rc}" 2

# ---- teardown.sh, with docker as the stand-in for the toolbox -----------------
stub docker <<'STUB'
#!/usr/bin/env bash
a="$*"; a="${a#compose run --rm -T toolbox }"; printf '%s\n' "${a}" >>"${D}/calls"
case "${a}" in
  *" state list") cat "${D}/state-list" ;;
  *"output -raw cluster_name") exit 1 ;;   # a destroy that died partway removes the outputs first
  *" show -json") cat "${D}/tf-state.out" ;;
  "jq "*) shift 6; exec jq "$@" ;;
  "gcloud container clusters list "*) cat "${D}/running"; [[ ! -e "${D}/partial" ]] || cat "${D}/partial" >&2 ;;
  kubectl*) [[ ! -e "${D}/kubectl-fails" ]] || exit 1 ;;
esac
STUB
down() { : >"${D}/calls"; (cd "${HERE}/.." && PATH="${T}/bin:${PATH}" PROJECT_ID=my-proj BILLING_ACCOUNT_ID=b bash "${HERE}/teardown.sh") >"${T}/err" 2>&1; rc=$?; }
has() { grep -c -- "$1" "${D}/calls"; }
rm -f "${T}"/d/*; state; echo dev-gke >"${D}/running"; down
is "teardown: the state has no cluster_name output (an earlier destroy died partway): it goes on" "${rc}|$(has ' destroy ')" "0|1"
is "teardown: the namespace goes in the state's own cluster, by name" "${rc}|$(has '^kubectl --context gke_my-proj_us-central1_dev-gke delete namespace messaging')|$(has '^kubectl ')|$(has ' destroy ')" "0|1|1|1"
echo '{"values":{"root_module":{"resources":[{"address":"module.networking.google_compute_network.main","mode":"managed","type":"google_compute_network","values":{"name":"dev-gke"}}]}}}' >"${D}/tf-state.out"; down
is "teardown: no cluster in the state: kubectl isn't called, the destroy runs" "${rc}|$(has '^kubectl ')|$(has ' destroy ')" "0|0|1"
echo '{"format_version":"1.0"}' >"${D}/tf-state.out"; down
is "teardown: an empty state: no kubectl, the destroy runs" "${rc}|$(has '^kubectl ')|$(has ' destroy ')" "0|0|1"
echo 'not json' >"${D}/tf-state.out"; down
is "teardown: the state can't be read: it stops before the destroy" "$((rc != 0))|$(has ' destroy ')" "1|0"
state; echo "${part}" >"${D}/partial"; : >"${D}/running"; down
is "teardown: the cluster list has a zone missing: it stops before the destroy" "$((rc != 0))|$(has ' destroy ')" "1|0"
rm "${D}/partial"; echo '{"values":{"root_module":{"resources":[{"mode":"managed","type":"google_container_cluster","values":{"name":"a"}},{"mode":"managed","type":"google_container_cluster","values":{"name":"b"}}]}}}' >"${D}/tf-state.out"; down
is "teardown: two clusters in the state: it stops before the destroy" "$((rc != 0))|$(has ' destroy ')" "1|0"
state; echo dev-gke >"${D}/running"; : >"${D}/kubectl-fails"; down
is "teardown: the namespace can't be deleted: it stops before the destroy" "$((rc != 0))|$(has ' destroy ')" "1|0"
: >"${D}/running"; down
is "teardown: the cluster is in the state and gone from the project: no kubectl, the destroy runs" "${rc}|$(has '^kubectl ')|$(has ' destroy ')" "0|0|1"

echo "env-inventory: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
