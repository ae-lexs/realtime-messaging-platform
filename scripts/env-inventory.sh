#!/usr/bin/env bash
# What the dev environment holds, for the factory's unattended teardown
# (ai-software-factory#24, D1). Every command is a read.
#
# Usage (from the repo root, on the host; it re-runs itself in the toolbox):
#   PROJECT_ID=my-project BILLING_ACCOUNT_ID=XXXXXX-XXXXXX-XXXXXX \
#     [REGION=us-central1] scripts/env-inventory.sh {expected|live|remaining}
#
#   expected   what `make deploy` of this checkout creates, before it does:
#              Terraform's plan, the manifests of k8s/overlays/dev, and what
#              deploy.sh makes itself (the redis-auth secret, the schema registry)
#   live       what `make teardown` would destroy now: every managed resource in
#              the Terraform state, what somebody put in the cluster, and the
#              schema registry. Not named: GKE's own namespaces and custom
#              resource definitions, an object whose owner is named (a pod of a
#              deployment), and kinds that hold no work (events, leases,
#              endpoints, cluster-wide roles)
#   remaining  what a deploy makes that costs money and is still there, read
#              from each Google Cloud API, and all that is in the state. No
#              output and exit 0: nothing of the deploy is left. Kafka, Redis
#              and the registry are read in REGION only. The state bucket stays
#
# One at a time in a checkout: each call runs `terraform init` there, and two at
# once collide on its lock, which is exit 1.
#
# Output, sorted: "project<TAB>PROJECT_ID" for the project the resources belong
# to (another project is printed as "project<TAB>other:<id>"; a Terraform
# resource that names no project counts as this one's), then one
# "resource<TAB><id>" per resource: tf/<address>, k8s/<namespace>/<Kind>/<name>,
# gcp/<kind>/<name>. PROJECT_ID and PROJECT_NUMBER stand for the project's own
# id and number, so a list can be kept in a note. `remaining` prints no project line.
#
# A read that fails is exit 1 with the reason on stderr, never an empty list:
# "nothing there" and "can't tell" must not look alike. So is a list that gcloud
# says may be incomplete (a zone that didn't answer). One exception is a
# service whose API is off in this very project (SERVICE_DISABLED): it holds nothing.
set -euo pipefail

usage() { sed -n '/^# Usage/,/^# service whose/p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
[[ $# -eq 1 ]] || usage
case "$1" in expected|live|remaining) ;; *) usage ;; esac
: "${PROJECT_ID:?set PROJECT_ID}"
: "${BILLING_ACCOUNT_ID:?set BILLING_ACCOUNT_ID}"
REGION="${REGION:-us-central1}"
BUCKET="${TF_STATE_BUCKET:-${PROJECT_ID}-tf-state}"
REGISTRY_ID="${SCHEMA_REGISTRY_ID:-messaging_dev}"
ENV_DIR="terraform/environments/dev"

if [[ -z "${IN_TOOLBOX:-}" ]]; then
  exec docker compose run --rm -T -e IN_TOOLBOX=1 -e PROJECT_ID="${PROJECT_ID}" \
    -e BILLING_ACCOUNT_ID="${BILLING_ACCOUNT_ID}" -e REGION="${REGION}" -e TF_STATE_BUCKET="${BUCKET}" \
    -e SCHEMA_REGISTRY_ID="${REGISTRY_ID}" toolbox bash scripts/env-inventory.sh "$1"
fi

die() { echo "env-inventory: $*" >&2; exit 1; }
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2
tmp_dir W
trap 'rm -rf "${W}"' EXIT
OUT="${W}/out"; : >"${OUT}"
add() { printf 'resource\t%s\n' "$1" >>"${OUT}"; }

NUMBER="$(gcloud projects describe "${PROJECT_ID}" --format='value(projectNumber)')" || die "can't read the project's number"
[[ "${NUMBER}" =~ ^[0-9]+$ ]] || die "the project's number reads '${NUMBER}'"

# A failed command's error on one line: from the first line that names one, else its last.
why() {
  local l
  l="$(grep -vE "^[[:space:]│╷╵]*\$" "$1" | grep -m1 -A3 -iE "error|denied|invalid" || tail -1 "$1")" || l=""
  tr "\n" " " <<<"${l:-no reason given}" | cut -c1-400
}
tf() { terraform -chdir="${ENV_DIR}" "$@"; }
tf_init() {
  tf init -no-color -input=false -reconfigure -backend-config="bucket=${BUCKET}" -backend-config="prefix=dev" >"${W}/init" 2>&1 \
    || die "terraform init failed: $(why "${W}/init")"
}
# ADDRESS<TAB>PROJECT lines on stdin; a resource with no project has "".
tf_rows() {
  local a p
  while IFS=$'\t' read -r a p; do
    [[ -n "${a}" ]] || die "a Terraform resource with no address"
    add "tf/${a}"
    p="${p#projects/}"
    case "${p}" in
      ""|"${PROJECT_ID}"|"${NUMBER}") ;;
      *) printf 'project\tother:%s\n' "${p}" >>"${OUT}" ;;
    esac
  done
}
state_rows() { # the managed resources in the state
  tf show -json >"${W}/state" 2>"${W}/err" || die "terraform show failed: $(why "${W}/err")"
  jq -r 'def res: (.resources // [])[], ((.child_modules // [])[] | res);
         [(.values.root_module // {}) | res | select(.mode == "managed")][] | [.address, (.values.project // "" | tostring)] | @tsv' \
    "${W}/state" >"${W}/rows" || die "can't read the Terraform state"
}
# The last error says an API is off, and in this project. A quota project or a
# credential's home project can have it off while this one runs the service, so
# every project the error names must be this one, and it must name one.
off_here() {
  local p named=""
  grep -qE 'SERVICE_DISABLED|has not been used in project|it is disabled' "${W}/err" || return 1
  grep -oE '(project |projects/|project=)[a-z0-9-]+' "${W}/err" >"${W}/named" || return 1
  while IFS= read -r p; do
    p="${p##*[ /=]}"
    case "${p}" in "${PROJECT_ID}"|"${NUMBER}") named=1 ;; *) return 1 ;; esac
  done <"${W}/named"
  [[ -n "${named}" ]]
}
# gcloud exits 0 with a warning when a zone or region didn't answer.
whole() { # what
  if grep -qiE 'did not respond|may be incomplete|unreachable' "${W}/err"; then die "the list of $1 is incomplete: $(tr '\n' ' ' <"${W}/err" | cut -c1-400)"; fi
}
# The value of one list call, or nothing when its API is off.
list() { # what command...
  local what="$1"; shift
  if "$@" >"${W}/list" 2>"${W}/err"; then whole "${what}"
  elif off_here; then : >"${W}/list"
  else die "can't list ${what}: $(why "${W}/err")"; fi
}
each() { # kind: one resource per line of the last list
  local n
  while IFS= read -r n; do if [[ -n "${n}" ]]; then add "gcp/$1/${n##*/}"; fi; done <"${W}/list"
}
registry() { # only the one teardown deletes
  list "schema registries" gcloud beta managed-kafka schema-registries list --location="${REGION}" --project="${PROJECT_ID}" --format='value(name)' --quiet
  if grep -qE "(^|/)${REGISTRY_ID}\$" "${W}/list"; then add "gcp/schema-registry/${REGISTRY_ID}"; fi
}

case "$1" in
  expected)
    tf_init
    tf plan -no-color -input=false -lock=false -out="${W}/plan" -var="project_id=${PROJECT_ID}" -var="billing_account_id=${BILLING_ACCOUNT_ID}" \
      -var="region=${REGION}" >"${W}/planlog" 2>&1 || die "terraform plan failed: $(why "${W}/planlog")"
    tf show -json "${W}/plan" >"${W}/state" 2>"${W}/err" || die "terraform show failed: $(why "${W}/err")"
    jq -r '.resource_changes[] | select(.mode == "managed" and (.change.actions | index("create")))
           | [.address, (.change.after.project // "" | tostring)] | @tsv' "${W}/state" >"${W}/rows" || die "can't read the plan"
    [[ -s "${W}/rows" ]] || die "the plan creates nothing"
    tf_rows <"${W}/rows"
    # kustomize prints each object's kind at column 0, and its name and
    # namespace directly under metadata.
    kubectl kustomize k8s/overlays/dev >"${W}/k8s" 2>"${W}/err" || die "kubectl kustomize failed: $(why "${W}/err")"
    awk '
      function flush() { if (kind != "") print (ns == "" ? "-" : ns) "/" kind "/" name; kind = name = ns = ""; meta = 0 }
      /^---/ { flush(); next }
      /^kind: / { kind = $2; next }
      /^metadata:/ { meta = 1; next }
      /^[^ ]/ { meta = 0 }
      meta && /^  name: / { name = $2 }
      meta && /^  namespace: / { ns = $2 }
      END { flush() }' "${W}/k8s" >"${W}/objs" || die "can't read the manifests"
    [[ -s "${W}/objs" ]] || die "the manifests hold no object"
    while IFS= read -r o; do add "k8s/${o}"; done <"${W}/objs"
    add "k8s/messaging/Secret/redis-auth"
    add "gcp/schema-registry/${REGISTRY_ID}"
    ;;

  live)
    tf_init
    state_rows
    tf_rows <"${W}/rows"
    jq -r 'def res: (.resources // [])[], ((.child_modules // [])[] | res);
           [(.values.root_module // {}) | res | select(.mode == "managed" and .type == "google_container_cluster")][] | .values.name' \
      "${W}/state" >"${W}/clusters" || die "can't read the clusters in the state"
    # A teardown that died between deleting the cluster and saving the state
    # leaves a cluster in the state that is not in the project: it holds nothing.
    gcloud container clusters list --project="${PROJECT_ID}" --quiet --format='value(name)' >"${W}/running" 2>"${W}/err" \
      || die "can't list GKE clusters: $(why "${W}/err")"
    whole "GKE clusters"
    while IFS= read -r c; do
      grep -qxF -- "${c}" "${W}/running" || continue
      export KUBECONFIG="${W}/kube-${c}"   # never the operator's own context
      gcloud container clusters get-credentials "${c}" --region "${REGION}" --project "${PROJECT_ID}" >"${W}/err" 2>&1 \
        || die "can't reach cluster ${c}: $(why "${W}/err")"
      kubectl get namespaces,deployments,statefulsets,daemonsets,replicasets,replicationcontrollers,jobs,cronjobs,pods,services,ingresses,configmaps,secrets,persistentvolumeclaims,persistentvolumes,serviceaccounts,horizontalpodautoscalers,poddisruptionbudgets,networkpolicies,roles,rolebindings,customresourcedefinitions,backendconfigs \
        -A -o json >"${W}/objs" 2>"${W}/err" || die "can't list what cluster ${c} holds: $(why "${W}/err")"
      # Not listed: GKE's namespaces and definitions, what Kubernetes puts in
      # every namespace, and what an object in this same list owns.
      jq -r '([.items[].metadata.uid // empty]) as $uids | .items[]
        | (.metadata.namespace // "-") as $ns | .kind as $k | .metadata.name as $n
        | (if $k == "Namespace" then $n else $ns end) as $in
        | select($in | test("^(kube-system|kube-public|kube-node-lease|gke-managed-.*|gke-gmp-system|gmp-system|gmp-public)$") | not)
        | select($k == "CustomResourceDefinition" and ($n | test("[.](gke[.]io|googleapis[.]com|cloud[.]google[.]com|k8s[.]io|x-k8s[.]io|cilium[.]io)$")) | not)
        | select(any(.metadata.ownerReferences[]?.uid; . as $u | $uids | index($u) != null) | not)
        | select(($k == "Namespace" and $n == "default") or ($k == "Service" and $ns == "default" and $n == "kubernetes")
                 or ($k == "ConfigMap" and $n == "kube-root-ca.crt") or ($k == "ServiceAccount" and $n == "default") | not)
        | "\($ns)/\($k)/\($n)"' "${W}/objs" >"${W}/names" || die "can't read what cluster ${c} holds"
      while IFS= read -r o; do add "k8s/${o}"; done <"${W}/names"
    done <"${W}/clusters"
    registry
    ;;

  remaining)
    tf_init
    state_rows
    while IFS=$'\t' read -r a _; do add "tf/${a}"; done <"${W}/rows"
    p=(--project="${PROJECT_ID}" --quiet)
    list "GKE clusters" gcloud container clusters list "${p[@]}" --format='value(name)'; each gke-cluster
    list "Kafka clusters" gcloud managed-kafka clusters list --location="${REGION}" "${p[@]}" --format='value(name)'; each kafka-cluster
    list "Redis instances" gcloud redis instances list --region="${REGION}" "${p[@]}" --format='value(name)'; each redis
    list "virtual machines" gcloud compute instances list "${p[@]}" --format='value(name)'; each vm
    list "disks" gcloud compute disks list "${p[@]}" --format='value(name)'; each disk
    list "addresses" gcloud compute addresses list "${p[@]}" --format='value(name)'; each address
    list "forwarding rules" gcloud compute forwarding-rules list "${p[@]}" --format='value(name)'; each forwarding-rule
    list "routers" gcloud compute routers list "${p[@]}" --format='value(name)'; each router
    list "Artifact Registry repositories" gcloud artifacts repositories list "${p[@]}" --format='value(name)'; each artifact-repository
    list "Firestore databases" gcloud firestore databases list "${p[@]}" --format='value(name)'; each firestore-database
    list "secrets" gcloud secrets list "${p[@]}" --format='value(name)'; each secret
    registry
    ;;
esac

[[ "$1" == remaining ]] || printf 'project\tPROJECT_ID\n' >>"${OUT}"
sort -u "${OUT}" | sed -e "s/${PROJECT_ID}/PROJECT_ID/g" -e "s/${NUMBER}/PROJECT_NUMBER/g"
