#!/usr/bin/env bash
# Tests for scripts/env-inventory.sh, for the namespace step of
# scripts/teardown.sh and for the window that scripts/deploy.sh puts on what it
# makes (#159). Offline: stand-ins for terraform, gcloud, kubectl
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
  *" plan "*) printf '%s\n' "$*" >"${D}/planned"; exec answer tf-plan ;;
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
if [[ "$1" == compute ]]; then echo "${CLOUDSDK_COMPUTE_ALLOW_PARTIAL_ERROR:-unset}" >>"${D}/partial-errors"; fi
# Unless told not to, gcloud's compute lists turn a failure into this warning and exit 0.
if [[ "$1" == compute && "${CLOUDSDK_COMPUTE_ALLOW_PARTIAL_ERROR:-true}" != false && "$*" != *" --format=json"* ]]; then
  k="${*%% list *}"; f="${D}/list-${k// /-}.fail"
  if [[ -f "${f}" ]]; then echo "WARNING: Some requests did not succeed." >&2; cat "${f}" >&2; exit 0; fi
fi
case "$*" in
  "container clusters get-credentials"*) exec answer credentials ;;
  *" clusters describe "*) exec answer "describe-${1}" ;;
  *" --format=json"*) a="$*"; k="${a%% list *}"; exec answer "json-${k// /-}" ;;
  *schema-registries*list*) exec answer registries ;;
  *" list "*) a="$*"; k="${a%% list *}"; exec answer "list-${k// /-}" ;;
esac
echo "stub gcloud: $*" >&2; exit 97
STUB
stub kubectl <<'STUB'
#!/usr/bin/env bash
case "$1" in kustomize) exec answer kustomize ;; api-resources) exec answer kinds ;; get)
  [[ " $* " == *" -A "* ]] || { echo "stub kubectl: not every namespace: $*" >&2; exit 97; }
  # kubectl leaves the writers out unless asked.
  echo "$2" >"${D}/asked"; echo "${KUBECONFIG:-none}" >"${D}/kubeconfig"
  [[ ! -f "${D}/objects.fail" ]] || exec answer objects
  w=false; [[ " $* " != *" --show-managed-fields"* ]] || w=true
  # Only the kinds asked for; "ingresses" and "networkpolicies" are Ingress and NetworkPolicy.
  exec jq --arg a "$2" --argjson w "${w}" '($a | split(",") | map(split(".")[0])) as $a
    | .items |= map(select((.kind | ascii_downcase) as $k | any($a[]; startswith($k | rtrimstr("y")))) | if $w then . else del(.metadata.managedFields) end)' "${D}/objects.out" ;; esac
echo "stub kubectl: $*" >&2; exit 97
STUB

export D="${T}/d"
KINDS="container-clusters managed-kafka-clusters redis-instances compute-instances compute-disks compute-addresses compute-forwarding-rules compute-routers artifacts-repositories firestore-databases secrets"
fresh() { # an empty environment
  local k
  rm -f "${T}"/d/*
  : >"${D}/tf-init.out"; : >"${D}/tf-plan.out"; : >"${D}/credentials.out"; : >"${D}/registries.out"
  echo 123456789012 >"${D}/number.out"; echo '{"format_version":"1.0"}' >"${D}/tf-state.out"
  for k in ${KINDS}; do : >"${D}/list-${k}.out"; echo '[]' >"${D}/json-${k}.out"; done
  printf '%s\n' namespaces configmaps secrets services serviceaccounts pods resourcequotas events nodes deployments.apps replicasets.apps ingresses.networking.k8s.io \
    gateways.gateway.networking.k8s.io httproutes.gateway.networking.k8s.io gatewayclasses.gateway.networking.k8s.io storageclasses.storage.k8s.io priorityclasses.scheduling.k8s.io \
    customresourcedefinitions.apiextensions.k8s.io computeclasses.cloud.google.com clusterroles.rbac.authorization.k8s.io roles.rbac.authorization.k8s.io leases.coordination.k8s.io >"${D}/kinds.out"
  assets
}
# The project's inventory: what is there before any deploy, and the arguments.
assets() { # one JSON object per argument
  local a; for a in "$@"; do [[ -n "${a}" ]] || { echo "FAIL: an empty asset in a case" >&2; exit 1; }; done
  { cat <<'J'
{"assetType":"cloudresourcemanager.googleapis.com/Project","name":"//cloudresourcemanager.googleapis.com/projects/my-proj","resource":{"data":{}}}
{"assetType":"serviceusage.googleapis.com/Service","name":"//serviceusage.googleapis.com/projects/123456789012/services/redis.googleapis.com","resource":{"data":{}}}
{"assetType":"compute.googleapis.com/Network","name":"//compute.googleapis.com/projects/my-proj/global/networks/default","resource":{"data":{"name":"default"}}}
{"assetType":"compute.googleapis.com/Subnetwork","name":"//compute.googleapis.com/projects/my-proj/regions/r1/subnetworks/default","resource":{"data":{"name":"default","network":"https://www.googleapis.com/compute/v1/projects/my-proj/global/networks/default"}}}
{"assetType":"iam.googleapis.com/ServiceAccount","name":"//iam.googleapis.com/projects/my-proj/serviceAccounts/11","resource":{"data":{"uniqueId":"11","email":"factory-readonly@my-proj.iam.gserviceaccount.com"}}}
{"assetType":"iam.googleapis.com/ServiceAccountKey","name":"//iam.googleapis.com/projects/my-proj/serviceAccounts/11/keys/abc","resource":{"data":{}}}
{"assetType":"storage.googleapis.com/Bucket","name":"//storage.googleapis.com/my-proj-tf-state","resource":{"data":{}}}
J
    printf '%s\n' "$@"; } | jq -s . >"${D}/json-asset.out"
}
asset() { # type name [data]
  jq -nc --arg t "$1" --arg n "$2" --argjson d "${3:-"{}"}" '{assetType: ($t | sub("/"; ".googleapis.com/")), name: "//\($t | sub("/.*"; "")).googleapis.com/\($n)", resource: {data: $d}}'
}
W1=20260301t100000z; W2=20260228t090000z
N1=projects/my-proj/global/networks/dev-vpc; R1=projects/my-proj/regions/us-central1/routers/dev-router; C1=projects/my-proj/locations/us-central1/clusters
state() { # one deployed environment, all of it made by window $1 (W1)
  local w="${1-${W1}}"
  cat >"${D}/tf-state.out" <<J
{"values":{"root_module":{"resources":[{"address":"data.google_project.this","mode":"data","type":"google_project","values":{"project":"other"}},
  {"address":"terraform_data.deploy_window","mode":"managed","type":"terraform_data","values":{"input":"${w}"}}],
 "child_modules":[{"resources":[{"address":"module.gke.google_container_cluster.main","mode":"managed","type":"google_container_cluster","values":{"id":"${C1}/dev-gke","name":"dev-gke","project":"my-proj","effective_labels":{"deploy-window":"${w}"}}},
   {"address":"module.kafka.google_managed_kafka_cluster.main","mode":"managed","type":"google_managed_kafka_cluster","values":{"id":"${C1}/dev-kafka","name":"dev-kafka","project":"my-proj","effective_labels":{"deploy-window":"${w}"}}},
   {"address":"module.net.google_compute_network.main","mode":"managed","type":"google_compute_network","values":{"id":"${N1}","name":"dev-vpc","project":"my-proj"}},
   {"address":"module.net.google_compute_router.main","mode":"managed","type":"google_compute_router","values":{"id":"${R1}","name":"dev-router","project":"my-proj"}}],
  "child_modules":[{"resources":[{"address":"module.a.module.b.google_x.y[\\"sa@my-proj.iam\\"]","mode":"managed","type":"google_x","values":{"project":"projects/123456789012"}}]}]}]}}}
J
  cat >"${D}/objects.out" <<J
{"items":[$(obj Namespace - messaging kubectl-client-side-apply "${w}"),$(obj Namespace - kube-system kubectl),$(obj Namespace - default kube-apiserver),
 $(obj Deployment messaging gateway kubectl-client-side-apply "${w}" '{"uid":"d1"}'),$(obj ReplicaSet messaging gateway-r kube-controller-manager "" '{"uid":"r1","ownerReferences":[{"kind":"Deployment","uid":"d1"}]}'),
 $(obj Pod messaging gateway-1 kubelet "" '{"ownerReferences":[{"kind":"ReplicaSet","uid":"r1"}]}'),
 $(obj Service default kubernetes kube-apiserver),$(obj ConfigMap messaging kube-root-ca.crt kube-controller-manager),
 {"kind":"ConfigMap","metadata":{"namespace":"kube-system","name":"ingress-uid"},"data":{"uid":"9477566b5bfba15a"}},
 {"kind":"Ingress","metadata":{"namespace":"messaging","name":"gateway","labels":{"deploy-window":"${w}"},"managedFields":[{"manager":"kubectl-client-side-apply"},{"manager":"glbc"}],
  "annotations":{"ingress.kubernetes.io/forwarding-rule":"k8s2-fr-abc-messaging-gateway-x","ingress.kubernetes.io/backends":"{\\"k8s1-9477566b-messaging-gateway-80-1\\":\\"HEALTHY\\"}"}}},
 $(obj Deployment kube-system dns kube-addon-manager)]}
J
  jq -n --arg n "${C1}/dev-gke" --arg w "${w}" '{name: "dev-gke", id: "2dbc5abde60842f7", selfLink: "https://container.googleapis.com/v1/\($n)", resourceLabels: {"deploy-window": $w}}' >"${D}/describe-container.out"
  jq -n --arg n "${C1}/dev-kafka" --arg w "${w}" '{name: $n, bootstrapAddress: "bootstrap.b7.us-central1.managedkafka.s.cloud.goog", labels: {"deploy-window": $w}}' >"${D}/describe-managed-kafka.out"
  jq -s . "${D}/describe-container.out" >"${D}/json-container-clusters.out"; jq -s . "${D}/describe-managed-kafka.out" >"${D}/json-managed-kafka-clusters.out"
  echo dev-gke >"${D}/list-container-clusters.out"
  echo "projects/my-proj/locations/r/schemaRegistries/messaging_dev" >"${D}/registries.out"
}
obj() { # kind namespace name writer [window] [more metadata]
  jq -nc --arg k "$1" --arg ns "$2" --arg n "$3" --arg m "$4" --arg w "${5:-}" --argjson x "${6:-"{}"}" '{kind: $k, metadata: ({name: $n} + (if $ns == "-" then {} else {namespace: $ns} end)
    + (if $m == "" then {} else {managedFields: [{manager: $m}]} end) + (if $w == "" then {} else {labels: {"deploy-window": $w}} end) + $x)}'
}
more() { jq -c --argjson o "$1" '.items += [$o]' "${D}/objects.out" >"${D}/x" && mv "${D}/x" "${D}/objects.out"; }
k8s() { grep -o 'k8s/.*' <<<"${out}" | tr '\t\n' '= '; }
found() { grep -oE '(asset|gcp)/.*' <<<"${out}" | tr '\t\n' '= '; }
inv() { out="$(cd "${HERE}/.." && PATH="${T}/bin:${PATH}" IN_TOOLBOX=1 PROJECT_ID=my-proj BILLING_ACCOUNT_ID=b bash "${HERE}/env-inventory.sh" "$@" 2>"${T}/err")"; rc=$?; }

pass=0; fail=0
is() { # name got want
  if [[ "$2" == "$3" ]]; then pass=$((pass + 1)); echo "PASS $1"; else fail=$((fail + 1)); printf 'FAIL %s\n  got  [%s]\n  want [%s]\n  err  [%s]\n' "$1" "$2" "$3" "$(tail -2 "${T}/err" 2>/dev/null)"; fi
}
t=$'\t'

fresh; inv live
is "live, nothing deployed: the project and no resource" "${rc}|${out}" "0|project${t}PROJECT_ID"
state; inv live
is "live: the state, the cluster and the registry, each with its window; no system object, no owned pod, no data source; ids replaced" "${rc}|${out}" "0|project${t}PROJECT_ID
resource${t}gcp/schema-registry/messaging_dev${t}${W1}
resource${t}k8s/-/Namespace/messaging${t}${W1}
resource${t}k8s/messaging/Deployment/gateway${t}${W1}
resource${t}k8s/messaging/Ingress/gateway${t}${W1}
resource${t}tf/module.a.module.b.google_x.y[\"sa@PROJECT_ID.iam\"]${t}${W1}
resource${t}tf/module.gke.google_container_cluster.main${t}${W1}
resource${t}tf/module.kafka.google_managed_kafka_cluster.main${t}${W1}
resource${t}tf/module.net.google_compute_network.main${t}${W1}
resource${t}tf/module.net.google_compute_router.main${t}${W1}
resource${t}tf/terraform_data.deploy_window${t}${W1}"
ours="k8s/-/Namespace/messaging=${W1} k8s/messaging/Deployment/gateway=${W1} k8s/messaging/Ingress/gateway=${W1} "
case "$(cat "${D}/kubeconfig")" in */kube-dev-gke) k=own ;; *) k="$(cat "${D}/kubeconfig")" ;; esac
is "live: kubectl runs on a config of its own, for the state's cluster" "${k}" own
is "live: it asks for every kind the cluster says it has" "$(cat "${D}/asked")" "$(paste -sd, "${D}/kinds.out")"

# ---- a kind the old lists missed (review 2, F4), in the cluster and in the project
fresh; state; more "$(obj Gateway messaging by-hand kubectl-client-side-apply)"; more "$(obj HTTPRoute messaging by-hand kubectl)"; inv live
is "live: a Gateway and a route somebody made in the cluster: named, no window" "${rc}|$(k8s)" "0|k8s/-/Namespace/messaging=${W1} k8s/messaging/Deployment/gateway=${W1} k8s/messaging/Gateway/by-hand=- k8s/messaging/HTTPRoute/by-hand=- k8s/messaging/Ingress/gateway=${W1} "
fresh; state; assets "$(asset networkservices/Gateway projects/my-proj/locations/us-central1/gateways/by-hand)" "$(asset sqladmin/Instance projects/my-proj/instances/db '{"labels":{"team":"x"}}')"; inv live
is "live: a Gateway and a database somebody made in the project: named, no window" "${rc}|$(found)" "0|asset/networkservices.googleapis.com/projects/PROJECT_ID/locations/us-central1/gateways/by-hand=- asset/sqladmin.googleapis.com/projects/PROJECT_ID/instances/db=- gcp/schema-registry/messaging_dev=${W1} "
fresh; assets "$(asset networkservices/Gateway projects/my-proj/locations/us-central1/gateways/by-hand "{\"labels\":{\"deploy-window\":\"${W2}\"}}")"; inv live
is "live: nothing in the state, a Gateway of an earlier window: named, with that window" "${rc}|$(found)" "0|asset/networkservices.googleapis.com/projects/PROJECT_ID/locations/us-central1/gateways/by-hand=${W2} "

# ---- the cluster: who wrote an object decides, not its kind
fresh; state
for o in "$(obj ReplicaSet default by-hand kubectl-create "" '{"uid":"r2"}')" "$(obj Pod default by-hand-1 kube-controller-manager "" '{"ownerReferences":[{"kind":"ReplicaSet","uid":"r2"}]}')" \
  "$(obj Pod default custom-1 widget-operator "" '{"ownerReferences":[{"kind":"Widget","uid":"w9"}]}')" "$(obj Pod gke-of-someone x some-tool)" "$(obj Pod kube-of-someone x some-tool)" \
  "$(obj Pod gke-managed-cim x some-tool)" "$(obj Pod gmp-system x some-tool)" "$(obj ConfigMap kube-system mine kubectl-create)" "$(obj ConfigMap kube-system mine-ssa kubectl)" \
  "$(obj ResourceQuota default q kubectl-create)" "$(obj StorageClass - fast kubectl-create)" "$(obj StorageClass - standard kube-addon-manager)" "$(obj PriorityClass - unknown "")" \
  "$(obj CustomResourceDefinition - podmonitorings.monitoring.googleapis.com x)" "$(obj CustomResourceDefinition - widgets.example.com x)" "$(obj CustomResourceDefinition - workloads.kueue.x-k8s.io kubectl-create '' '{"uid":"c1"}')" \
  "$(obj ConfigMap default owned-by-definition kubectl-create "" '{"ownerReferences":[{"kind":"CustomResourceDefinition","uid":"c1"}]}')" "$(obj GatewayClass - gke-l7-rilb "")" "$(obj GatewayClass - mine "")" \
  "$(obj ClusterRole - system:node kube-apiserver)" "$(obj Role kube-system system:gke-kcm-ccm-leader-election kubectl)" "$(obj Event default e x)" "$(obj Lease default l x)" "$(obj Deployment messaging other-window kubectl-client-side-apply "${W2}")" \
  "$(obj ServiceAccount messaging default "")" "$(obj Service default other-kubernetes some-tool)" "$(obj Service gke-of-someone kubernetes some-tool)" "$(obj ConfigMap messaging of-the-deployment some-tool "" '{"ownerReferences":[{"kind":"Deployment","uid":"d1"}]}')" \
  "$(obj StorageClass - gke-odd some-tool "" '{"labels":{"addonmanager.kubernetes.io/mode":"Reconcile"}}')" '{"kind":"ComputeClass","apiVersion":"cloud.google.com/v1","metadata":{"name":"auto","managedFields":[{"manager":"some-tool"}]}}' \
  '{"kind":"ComputeClass","apiVersion":"cloud.google.com/v1","metadata":{"name":"mine","managedFields":[{"manager":"kubectl-create"}]}}'; do more "${o}"; done
inv live
is "live: the cluster's objects a person or an unknown tool made are named, whatever the kind; the control plane's are not" "${rc}|$(k8s | tr ' ' '\n' | grep -vxF "$(tr ' ' '\n' <<<"${ours% }")" | tr '\n' ' ')" \
  "0|k8s/-/ComputeClass/mine=- k8s/-/CustomResourceDefinition/widgets.example.com=- k8s/-/CustomResourceDefinition/workloads.kueue.x-k8s.io=- k8s/-/GatewayClass/mine=- k8s/-/PriorityClass/unknown=- k8s/-/StorageClass/fast=- k8s/default/ConfigMap/owned-by-definition=- k8s/default/Pod/custom-1=- k8s/default/ReplicaSet/by-hand=- k8s/default/ResourceQuota/q=- k8s/default/Service/other-kubernetes=- k8s/gke-of-someone/Pod/x=- k8s/gke-of-someone/Service/kubernetes=- k8s/kube-of-someone/Pod/x=- k8s/kube-system/ConfigMap/mine=- k8s/kube-system/ConfigMap/mine-ssa=- k8s/messaging/Deployment/other-window=${W2} "

# ---- the project: what the state's resources make is theirs, and nothing else
L="https://www.googleapis.com/compute/v1"; K="Created by Managed Kafka for endpoint bootstrap.b7.us-central1.managedkafka.s.cloud.goog"
derived() { # network, GKE id, Kafka domain, Ingress uid, cluster path, router
  asset compute/Network "$1"
  asset compute/Route projects/my-proj/global/routes/default-route-1 "{\"name\":\"default-route-1\",\"network\":\"${L}/$1\"}"
  asset compute/Address projects/my-proj/regions/us-central1/addresses/nat-auto-1 "{\"name\":\"nat-auto-1\",\"purpose\":\"NAT_AUTO\",\"users\":[\"${L}/$6\"]}"
  asset compute/Firewall "projects/my-proj/global/firewalls/gke-dev-gke-$2-all" "{\"name\":\"gke-dev-gke-$2-all\",\"network\":\"${L}/$1\"}"
  asset compute/Firewall "projects/my-proj/global/firewalls/k8s-fw-l7--$4" "{\"name\":\"k8s-fw-l7--$4\"}"
  asset compute/BackendService "projects/my-proj/global/backendServices/k8s1-${4:0:8}-messaging-gateway-80-1" "{\"name\":\"k8s1-${4:0:8}-messaging-gateway-80-1\"}"
  asset compute/ForwardingRule projects/my-proj/regions/r/forwardingRules/gmk-1 "{\"name\":\"gmk-1\",\"description\":\"Created by Managed Kafka for endpoint bootstrap.$3\"}"
  asset servicedirectory/Service projects/my-proj/locations/us-central1/namespaces/goog-psc-default/services/gmk-1 '{"name":"x"}'
  asset servicedirectory/Service "projects/my-proj/locations/us-central1/namespaces/goog-psc-default/services/gk3-dev-gke-$2-9-pe" '{"name":"x"}'
  asset dns/ManagedZone projects/123456789012/managedZones/77 "{\"id\":\"77\",\"dnsName\":\"$3.\"}"
  asset dns/ResourceRecordSet projects/123456789012/locations/global/managedZones/77/rrsets/a/A '{"name":"a."}'
  asset dns/ResponsePolicy projects/my-proj/locations/global/responsePolicies/78 "{\"id\":\"78\",\"gkeClusters\":[{\"gkeClusterName\":\"$5\"}]}"
  asset k8s.io/Pod "$5/k8s/namespaces/kube-system/pods/p" | sed 's#//k8s.io.googleapis.com#//container.googleapis.com#'
}
fresh; state; A=(); while IFS= read -r l; do A+=("${l}"); done < <(derived "${N1}" 2dbc5abd b7.us-central1.managedkafka.s.cloud.goog 9477566b5bfba15a "${C1}/dev-gke" "${R1}")
assets "${A[@]}"; inv live
is "live: what the state's resources made by themselves isn't named: its parent is" "${rc}|$(found)" "0|gcp/schema-registry/messaging_dev=${W1} "
A=(); while IFS= read -r l; do A+=("${l}"); done < <(derived projects/my-proj/global/networks/other 99999999 zz.us-central1.managedkafka.s.cloud.goog 0123456789abcdef "${C1}/other" projects/my-proj/regions/us-central1/routers/other)
fresh; state; assets "${A[@]}"; inv live
is "live: the same kinds beside it, of another network and other clusters: each one is named" "${rc}|$(found | tr ' ' '\n' | grep -c '^asset/.*=-$')" "0|13"
# Assigned first: bash 3.2 expands braces inside "$(...)".
a1=$(asset compute/Firewall projects/my-proj/global/firewalls/mine "{\"name\":\"mine\",\"network\":\"${L}/${N1}\"}")
a2=$(asset compute/Address projects/my-proj/regions/r/addresses/nat '{"name":"nat","purpose":"NAT_AUTO","users":[]}')
a3=$(asset compute/Firewall projects/my-proj/global/firewalls/gke-dev-gke-2dbc5abd-x "{\"name\":\"gke-dev-gke-2dbc5abd-x\",\"network\":\"${L}/projects/my-proj/global/networks/other\"}")
a4=$(asset compute/Network "${N1}-2")
fresh; state; assets "${a1}" "${a2}" "${a3}" "${a4}"; inv live
is "live: a rule somebody made in the state's network, an address with no router, a rule like GKE's in another network, a network whose name starts like the state's: named" "${rc}|$(found | grep -o 'asset/[^ ]*' | wc -l | tr -d ' ')" "0|4"
a1=$(asset container/Cluster "${C1}/old" "{\"resourceLabels\":{\"deploy-window\":\"${W2}\"}}")
fresh; assets "${a1}"; inv live
is "live: a cluster an earlier window left, by the label clusters have" "${rc}|$(found)" "0|asset/container.googleapis.com/projects/PROJECT_ID/locations/us-central1/clusters/old=${W2} "
fresh; assets "$(asset compute/Network "${N1}")" "$(asset container/Cluster "${C1}/dev-gke")" "$(asset container/NodePool "${C1}/dev-gke/nodePools/a")"; inv live
is "live: an empty state and an inventory that still shows the deployment: named, a cluster with all in it as one" "${rc}|$(found)" "0|asset/compute.googleapis.com/projects/PROJECT_ID/global/networks/dev-vpc=- asset/container.googleapis.com/projects/PROJECT_ID/locations/us-central1/clusters/dev-gke=- "
fresh; jq -n '[{name: "pvc-1", selfLink: "https://www.googleapis.com/compute/v1/projects/my-proj/zones/z/disks/pvc-1"}]' >"${D}/json-compute-disks.out"; inv live
is "live: a disk the inventory doesn't show yet: its own API does" "${rc}|$(found)" "0|asset/compute.googleapis.com/projects/PROJECT_ID/zones/z/disks/pvc-1=- "
fresh; state; echo "projects/my-proj/locations/r/schemaRegistries/other" >>"${D}/registries.out"; inv live
is "live: another schema registry is somebody else's" "${rc}|$(found)" "0|gcp/schema-registry/messaging_dev=${W1} gcp/schema-registry/other=- "

# ---- whose it is
fresh; state "${W2}"; inv live
is "live: another window's deployment says so on every line" "${rc}|$(grep -c "${t}${W2}\$" <<<"${out}")|$(grep -c '^resource' <<<"${out}")" "0|10|10"
fresh; state; sed 's/"input":"[^"]*"/"input":""/' "${D}/tf-state.out" >"${D}/x" && mv "${D}/x" "${D}/tf-state.out"; inv live
is "live: a state with no stamp: what can't carry a label has no window" "${rc}|$(grep -cE "^resource${t}tf/.*${t}-\$" <<<"${out}")|$(grep -cE "^resource${t}tf/.*${t}${W1}\$" <<<"${out}")" "0|4|2"
fresh; state; sed 's/"effective_labels":{[^}]*}/"effective_labels":{}/' "${D}/tf-state.out" >"${D}/x" && mv "${D}/x" "${D}/tf-state.out"; inv live
is "live: a cluster that could carry the label and doesn't has no window, whatever the stamp" "${rc}|$(grep -cE "_cluster.main${t}-\$" <<<"${out}")" "0|2"
fresh; state; sed "s/${W1}/${W2}/" "${D}/describe-managed-kafka.out" >"${D}/x" && mv "${D}/x" "${D}/describe-managed-kafka.out"; inv live
is "live: a schema registry has the label its Kafka cluster has now" "$(grep registry <<<"${out}")" "resource${t}gcp/schema-registry/messaging_dev${t}${W2}"
fresh; state; echo '[]' >"${D}/json-container-clusters.out"; echo gone >"${D}/credentials.fail"; inv live
is "live: a cluster in the state and not in the project holds nothing" "${rc}|$(grep -c k8s/ <<<"${out}")" "0|0"

# ---- what can't be read is never "nothing there"
echo '[]' >"${D}/empty"
fresh; cp "${D}/empty" "${D}/json-asset.out" 2>/dev/null || echo '[]' >"${D}/json-asset.out"; inv live
is "live: an inventory that doesn't show the project itself is no answer: exit 1" "${rc}|${out}" "1|"
fresh; echo "ERROR: (gcloud.asset.list) PERMISSION_DENIED: Cloud Asset API has not been used in project my-proj before or it is disabled. SERVICE_DISABLED" >"${D}/json-asset.fail"; inv live
is "live: the inventory's API is off: exit 1, not an empty project" "${rc}|${out}" "1|"
fresh; state; echo "ERROR: denied" >"${D}/json-container-clusters.fail"; inv live
is "live: clusters can't be listed: exit 1, nothing printed" "${rc}|${out}" "1|"
part="WARNING: The following zones did not respond: us-central1-a. List results may be incomplete."
fresh; state; echo '[]' >"${D}/json-container-clusters.out"; echo "${part}" >"${D}/json-container-clusters.warn"; inv live
is "live: a cluster list with a zone missing: exit 1, nothing printed" "${rc}|${out}" "1|"
fresh; state; : >"${D}/kinds.out"; inv live
is "live: a cluster that names no kind is no answer: exit 1" "${rc}|${out}" "1|"
fresh; echo "${part}" >"${D}/json-asset.warn"; inv live
is "live: an inventory that came back in part: exit 1, nothing printed" "${rc}|${out}" "1|"
fresh; state; echo "WARNING: something else" >"${D}/json-container-clusters.warn"; inv live
is "live: another warning doesn't stop it" "${rc}|$(grep -c k8s/ <<<"${out}")" "0|3"
fresh; state
sed 's/"project":"my-proj"/"project":"prod-proj"/' "${D}/tf-state.out" >"${D}/x" && mv "${D}/x" "${D}/tf-state.out"; inv live
is "live: a resource of another project is named as such" "$(grep -c "^project${t}other:prod-proj$" <<<"${out}")" 1
for f in tf-init tf-state credentials objects registries number kinds json-asset describe-container describe-managed-kafka json-secrets; do
  fresh; state; echo "Error: boom ${f}" >"${D}/${f}.fail"; inv live
  is "live: ${f} can't be read: exit 1, nothing printed, the reason" "${rc}|${out}|$(grep -c '^env-inventory: ' "${T}/err")" "1||1"
done

fresh; inv remaining
is "remaining: nothing left: the project and no resource" "${rc}|${out}" "0|project${t}PROJECT_ID"
is "remaining: every compute list is told to fail and not to warn" "$(sort -u "${D}/partial-errors")" false
echo "projects/my-proj/disks/pvc-1" >"${D}/list-compute-disks.out"; state; inv remaining
is "remaining: a disk, the state and the registry are named" "${rc}|${out}" "0|project${t}PROJECT_ID
resource${t}gcp/disk/pvc-1
resource${t}gcp/gke-cluster/dev-gke
resource${t}gcp/schema-registry/messaging_dev
resource${t}tf/module.a.module.b.google_x.y[\"sa@PROJECT_ID.iam\"]
resource${t}tf/module.gke.google_container_cluster.main
resource${t}tf/module.kafka.google_managed_kafka_cluster.main
resource${t}tf/module.net.google_compute_network.main
resource${t}tf/module.net.google_compute_router.main
resource${t}tf/terraform_data.deploy_window"
for k in ${KINDS}; do
  fresh; echo "ERROR: denied" >"${D}/list-${k}.fail"; inv remaining
  is "remaining: ${k} can't be listed: exit 1, never empty" "${rc}|${out}" "1|"
done
# The words of each kind of list when a part of it failed (review 2, N1 and N2).
for k in ${KINDS} registries; do
  f="list-${k}"
  case "${k}" in compute-*) m="WARNING: Some requests did not succeed."$'\n'" - Required 'compute.disks.list' permission for 'projects/my-proj'" ;;
    artifacts-*) m="WARNING: Failed to list repositories for project my-proj in location us-west1" ;; registries) f="${k}"; m="${part}" ;; *) m="${part}" ;; esac
  fresh; echo "${m}" >"${D}/${f}.warn"; inv remaining
  is "remaining: ${k} listed in part: exit 1, never empty" "${rc}|${out}" "1|"
done
off() { echo "ERROR: (gcloud) PERMISSION_DENIED: Cloud Memorystore for Redis API has not been used in project $1 before or it is disabled. reason: SERVICE_DISABLED consumer: projects/$1" >"${D}/$2.fail"; }
for p in my-proj 123456789012; do
  fresh; off "${p}" list-redis-instances; inv remaining
  is "remaining: a service whose API is off in this project (${p}) holds nothing" "${rc}|${out}" "0|project${t}PROJECT_ID"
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
is "expected: the plan is the deploy's, the window with it" "$(grep -c -- "-var=deploy_window=$" "${D}/planned")" 1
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
  "gcloud container clusters describe "*) cat "${D}/cluster-window" ;;
  *" get namespace messaging "*) cat "${D}/namespace" ;;
  *" init "*|*" destroy "*|*" state rm "*) ;;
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

# ---- teardown.sh for a window, as the factory's timer runs it (ai-software-factory#267)
downw() { : >"${D}/calls"; (cd "${HERE}/.." && PATH="${T}/bin:${PATH}" PROJECT_ID=my-proj BILLING_ACCOUNT_ID=b DEPLOY_WINDOW="${W1}" bash "${HERE}/teardown.sh") >"${T}/err" 2>&1; rc=$?; }
touched() { grep -cE ' destroy | delete | state rm ' "${D}/calls"; }
ready() { rm -f "${T}"/d/*; state "$1"; echo dev-gke >"${D}/running"; : >"${D}/state-list"; echo "$2" >"${D}/cluster-window"; obj Namespace - messaging x "$3" >"${D}/namespace"; }
ready "${W1}" "${W1}" "${W1}"; downw
is "teardown of a window: the stamp, the cluster and the namespace are its own: all goes" "${rc}|$(has ' delete namespace messaging')|$(has ' destroy ')" "0|1|1"
for c in "${W2} ${W1} ${W1} another window's state" "${W1} ${W2} ${W1} another window's cluster" "${W1} ${W1} ${W2} another window's namespace"; do
  read -r a b n name <<<"${c}"; ready "${a}" "${b}" "${n}"; downw
  is "teardown of a window: ${name}: nothing deleted" "$((rc != 0))|$(touched)|$(grep -c 'nothing was deleted' "${T}/err")" "1|0|1"
done
ready "${W1}" "" "${W1}"; downw; is "teardown of a window: a cluster with no label: nothing deleted" "$((rc != 0))|$(touched)" "1|0"
ready "${W1}" "${W1}" ""; downw; is "teardown of a window: a namespace with no label: nothing deleted" "$((rc != 0))|$(touched)" "1|0"
ready "" "${W1}" "${W1}"; downw; is "teardown of a window: a state with no stamp: nothing deleted" "$((rc != 0))|$(touched)" "1|0"
ready "${W1}" "${W1}" "${W1}"; : >"${D}/namespace"; downw; is "teardown of a window: the namespace is gone already: it goes on" "${rc}|$(has ' destroy ')" "0|1"
ready "${W1}" "${W1}" "${W1}"; echo '{"format_version":"1.0"}' >"${D}/tf-state.out"; downw; is "teardown of a window: an empty state: it goes on" "${rc}|$(has ' destroy ')" "0|1"
ready "${W2}" "${W2}" "${W2}"; down; is "teardown by hand: it asks for no window" "${rc}|$(has ' delete namespace messaging')|$(has ' destroy ')" "0|1|1"

# ---- deploy.sh: what it makes carries the window from its creation
stub curl <<'STUB'
#!/usr/bin/env bash
echo 203.0.113.9
STUB
stub proto-gen <<'STUB'
#!/usr/bin/env bash
STUB
stub docker <<'STUB'
#!/usr/bin/env bash
case "$1" in login) cat >/dev/null; exit 0 ;; build|push) exit 0 ;; esac
a="$*"; a="${a#compose run --rm -T toolbox }"; printf '%s\n' "${a}" >>"${D}/calls"
case "${a}" in
  *" show -json") cat "${D}/tf-state.out" ;;
  "jq "*) shift 6; exec jq "$@" ;;
  *" output -raw "*) echo "out-${a##* }" ;;
esac
STUB
mkdir -p "${T}/deploy/scripts"; cp "${HERE}/deploy.sh" "${T}/deploy/scripts/"
for f in proto-gen auth-keys schema; do cp "${T}/bin/proto-gen" "${T}/deploy/scripts/${f}.sh"; done
up() { : >"${D}/calls"; (cd "${T}/deploy" && PATH="${T}/bin:${PATH}" PROJECT_ID=my-proj BILLING_ACCOUNT_ID=b IMAGE_TAG=t DEPLOY_WINDOW="$1" bash scripts/deploy.sh) >"${T}/err" 2>&1; rc=$?; }
rm -f "${T}"/d/*; echo '{"format_version":"1.0"}' >"${D}/tf-state.out"; up "${W1}"
is "deploy: Terraform gets the window" "${rc}|$(grep ' apply ' "${D}/calls" | grep -c -- "-var=deploy_window=${W1} ")" "0|1"
is "deploy: every object sent to the cluster is labelled on its way" "$(grep -c 'kubectl apply -f -' "${D}/calls")|$(grep 'kubectl apply -f -' "${D}/calls" | grep -c "| kubectl label --local -f - deploy-window=${W1} -o json | kubectl apply")" "3|3"
state "${W1}"; up "${W1}"; is "deploy: it goes on with its own window's state" "${rc}|$(has ' apply -input')" "0|1"
state "${W2}"; up "${W1}"; is "deploy: another window's state: it stops before the apply" "$((rc != 0))|$(has ' apply ')" "1|0"
state ""; up "${W1}"; is "deploy: a state with no stamp: it stops before the apply" "$((rc != 0))|$(has ' apply ')" "1|0"
state "${W2}"; up ""; is "deploy by hand: no window, no label" "${rc}|$(has 'label --local')|$(has ' apply -input')" "0|0|1"
up 'x; rm -rf y'; is "deploy: a window that isn't lowercase letters and digits: refused before anything" "${rc}|$(wc -l <"${D}/calls" | tr -d ' ')" "2|0"

echo "env-inventory: ${pass} passed, ${fail} failed"
[[ ${fail} -eq 0 ]]
