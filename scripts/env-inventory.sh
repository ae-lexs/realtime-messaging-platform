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
#   live       what the project holds now that wasn't there before any deploy,
#              and the window that made each. From two sources, and what either
#              one shows counts (Alexis, 2026-12-27):
#              - Cloud Asset Inventory, for the whole project and every kind it
#                knows (scripts/lib/project-assets.jq). It can be hours late: a
#                thing just made may be missing, a thing just deleted still there
#              - direct reads, which are not late: the Terraform state, every kind
#                each cluster says it can list (scripts/lib/cluster-objects.jq),
#                the schema registries, and what `remaining` asks for
#              Not named: what scripts/dev-baseline.txt lists, what a resource of
#              the state made by itself (its parent stands for it: a load
#              balancer for its Ingress, Kafka's addresses for the cluster), and
#              what GKE keeps in its own cluster. All else is named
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
# gcp/<kind>/<name>, asset/<the inventory's name>. PROJECT_ID and PROJECT_NUMBER
# stand for the project's own id and number, so a list can be kept in a note.
#
# `live` has a third field, the window that made the resource, or "-" for none:
# the value of DEPLOY_WINDOW that deploy.sh put on it as the label deploy-window
# when it made it. A Terraform kind that can't carry a label has the window its
# state is stamped with (terraform_data.deploy_window), and a schema registry has
# its Kafka cluster's label (ai-software-factory#267).
#
# `live` needs the Cloud Asset API in the project, once:
#   gcloud services enable cloudasset.googleapis.com
#
# A read that fails is exit 1 with the reason on stderr, never an empty list:
# "nothing there" and "can't tell" must not look alike. So is a list that gcloud
# says may be incomplete (a zone that didn't answer). One exception is a
# service whose API is off in this very project (SERVICE_DISABLED): it holds nothing.
# That never goes for the inventory itself.
set -euo pipefail

usage() { sed -n '/^# Usage/,/^# That never goes/p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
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
    -e SCHEMA_REGISTRY_ID="${REGISTRY_ID}" -e DEPLOY_WINDOW="${DEPLOY_WINDOW:-}" toolbox bash scripts/env-inventory.sh "$1"
fi

die() { echo "env-inventory: $*" >&2; exit 1; }
# shellcheck source=scripts/lib/tmp.sh  # followed with -x (make lint)
. "${BASH_SOURCE%/*}/lib/tmp.sh" || exit 2
tmp_dir W
trap 'rm -rf "${W}"' EXIT
OUT="${W}/out"; : >"${OUT}"
# resource ID [WINDOW]: `live` gives a window for every one.
add() { printf 'resource\t%s%s\n' "$1" "${2:+$'\t'$2}" >>"${OUT}"; }
# A failed compute call is exit 1, not a warning and a shorter list.
export CLOUDSDK_COMPUTE_ALLOW_PARTIAL_ERROR=false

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
# ADDRESS<TAB>PROJECT[<TAB>WINDOW] lines on stdin; "" is no project.
tf_rows() {
  local a p w
  while IFS=$'\x1f' read -r a p w; do
    [[ -n "${a}" ]] || die "a Terraform resource with no address"
    add "tf/${a}" "${w}"
    p="${p#projects/}"
    case "${p}" in
      ""|"${PROJECT_ID}"|"${NUMBER}") ;;
      *) printf 'project\tother:%s\n' "${p}" >>"${OUT}" ;;
    esac
  done < <(tr '\t' '\037')   # a tab is whitespace to read, and an empty field would go missing
}
# The managed resources in the state, each with its window. A kind that takes
# labels has effective_labels, whatever its label; the others go by the stamp.
state_rows() {
  tf show -json >"${W}/state" 2>"${W}/err" || die "terraform show failed: $(why "${W}/err")"
  jq -r 'def res: (.resources // [])[], ((.child_modules // [])[] | res);
         [(.values.root_module // {}) | res | select(.mode == "managed")] as $all
         | ([$all[] | select(.address == "terraform_data.deploy_window") | .values.input // ""] | first // "") as $stamp
         | $all[] | [.address, (.values.project // "" | tostring),
             (if .values | has("effective_labels") then (.values.effective_labels // {})["deploy-window"] else $stamp end | . // "" | if . == "" then "-" else . end)] | @tsv' \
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
  if grep -qiE 'did not respond|may be incomplete|unreachable|did not succeed|failed to list' "${W}/err"; then die "the list of $1 is incomplete: $(tr '\n' ' ' <"${W}/err" | cut -c1-400)"; fi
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
registries() { list "schema registries" gcloud beta managed-kafka schema-registries list --location="${REGION}" --project="${PROJECT_ID}" --format='value(name)' --quiet; }
# What costs money, each asked from its own API: CALL WHAT KIND ASSET-HOST LIST-COMMAND.
# The host is the inventory's name for the service, so `live` can match the two.
billable() {
  local r=(--location="${REGION}")
  "$1" "GKE clusters" gke-cluster container/Cluster container clusters
  "$1" "Kafka clusters" kafka-cluster managedkafka/Cluster managed-kafka clusters "${r[@]}"
  "$1" "Redis instances" redis redis/Instance redis instances --region="${REGION}"
  "$1" "virtual machines" vm compute/Instance compute instances
  "$1" "disks" disk compute/Disk compute disks
  "$1" "addresses" address compute/Address compute addresses
  "$1" "forwarding rules" forwarding-rule compute/ForwardingRule compute forwarding-rules
  "$1" "routers" router compute/Router compute routers
  "$1" "Artifact Registry repositories" artifact-repository artifactregistry/Repository artifacts repositories
  "$1" "Firestore databases" firestore-database firestore/Database firestore databases
  "$1" "secrets" secret secretmanager/Secret secrets
}
# group... [flag] -> gcloud group... list flag --project
ask() { # what format group... [--flag]
  local what="$1" format="$2" flag=(); shift 2
  if [[ "${!#}" == --* ]]; then flag=("${!#}"); set -- "${@:1:$#-1}"; fi
  list "${what}" gcloud "$@" list ${flag[@]+"${flag[@]}"} --project="${PROJECT_ID}" --quiet --format="${format}"
}
names() { ask "$1" 'value(name)' "${@:4}"; each "$2"; }
# The same lists as assets, for project-assets.jq, one file each.
as_assets() {
  local t="$3"
  ask "$1" json "${@:4}"
  [[ -s "${W}/list" ]] || echo '[]' >"${W}/list"
  jq --arg t "${t%/*}.googleapis.com/${t#*/}" '[.[] | {assetType: $t, resource: {data: .},
      name: ("//" + ($t | sub("/.*"; "")) + "/" + (.selfLink // .name | sub("^https?://[^/]+/(compute/)?v1/"; "")))}]' \
    "${W}/list" >"${W}/direct-$2.json" || die "can't read the list of $1"
}

case "$1" in
  expected)
    tf_init
    tf plan -no-color -input=false -lock=false -out="${W}/plan" -var="project_id=${PROJECT_ID}" -var="billing_account_id=${BILLING_ACCOUNT_ID}" \
      -var="region=${REGION}" -var="deploy_window=${DEPLOY_WINDOW:-}" >"${W}/planlog" 2>&1 || die "terraform plan failed: $(why "${W}/planlog")"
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
           [(.values.root_module // {}) | res | select(.mode == "managed" and (.type == "google_container_cluster" or .type == "google_managed_kafka_cluster"))][]
           | [.type, .values.name] | @tsv' "${W}/state" >"${W}/clusters" || die "can't read the clusters in the state"
    # A teardown that died between deleting the cluster and saving the state
    # leaves a cluster in the state that is not in the project: it holds nothing.
    billable as_assets
    echo '{"items":[]}' >"${W}/objects-0"; echo '{}' >"${W}/parent-0"
    n=0
    while IFS=$'\t' read -r type c; do
      n=$((n + 1))
      if [[ "${type}" == google_managed_kafka_cluster ]]; then
        path="managedkafka.googleapis.com/projects/${PROJECT_ID}/locations/${REGION}/clusters/${c}"; describe=(managed-kafka clusters describe "${c}" --location="${REGION}")
      else
        path="container.googleapis.com/projects/${PROJECT_ID}/locations/${REGION}/clusters/${c}"; describe=(container clusters describe "${c}" --region="${REGION}")
      fi
      jq -se --arg p "//${path}" --arg n "${NUMBER}" --arg id "${PROJECT_ID}" 'any(.[][]; (.name | gsub("projects/\($n)/"; "projects/\($id)/")) == $p)' "${W}"/direct-*.json >/dev/null || continue
      gcloud "${describe[@]}" --project="${PROJECT_ID}" --quiet --format=json >"${W}/parent-${n}" 2>"${W}/err" || die "can't describe cluster ${c}: $(why "${W}/err")"
      [[ "${type}" == google_container_cluster ]] || continue
      export KUBECONFIG="${W}/kube-${c}"   # never the operator's own context
      gcloud container clusters get-credentials "${c}" --region "${REGION}" --project "${PROJECT_ID}" >"${W}/err" 2>&1 \
        || die "can't reach cluster ${c}: $(why "${W}/err")"
      kubectl api-resources --verbs=list -o name >"${W}/kinds" 2>"${W}/err" || die "can't read which kinds cluster ${c} has: $(why "${W}/err")"
      [[ -s "${W}/kinds" ]] || die "cluster ${c} names no kind"
      kubectl get "$(paste -sd, "${W}/kinds")" -A -o json --show-managed-fields >"${W}/objects-${n}" 2>"${W}/err" \
        || die "can't list what cluster ${c} holds: $(why "${W}/err")"
      jq -r -f scripts/lib/cluster-objects.jq "${W}/objects-${n}" >"${W}/names" || die "can't read what cluster ${c} holds"
      while IFS=$'\t' read -r o w; do add "k8s/${o}" "${w}"; done <"${W}/names"
    done <"${W}/clusters"
    # What the registry has to say for itself: its Kafka cluster's label.
    jq -rs '[.[] | select(.bootstrapAddress) | (.labels // {})["deploy-window"] // "-"] | if length == 1 then .[0] else "-" end' "${W}"/parent-* >"${W}/kafka" || die "can't read the Kafka cluster"
    registries
    while IFS= read -r r; do
      [[ -n "${r}" ]] || continue
      # Only the one deploy.sh makes: any other is somebody else's.
      if [[ "${r##*/}" == "${REGISTRY_ID}" ]]; then add "gcp/schema-registry/${r##*/}" "$(<"${W}/kafka")"; else add "gcp/schema-registry/${r##*/}" "-"; fi
    done <"${W}/list"
    gcloud asset list --project="${PROJECT_ID}" --content-type=resource --quiet --format=json >"${W}/assets" 2>"${W}/err" \
      || die "can't read the asset inventory: $(why "${W}/err")"
    whole "assets"
    # The project is an asset of its own: a list without it is no answer.
    jq -e 'any(.[]; .assetType == "cloudresourcemanager.googleapis.com/Project")' "${W}/assets" >/dev/null || die "the asset inventory doesn't show the project itself"
    jq -s 'add | unique_by([.name, .assetType])' "${W}/assets" "${W}"/direct-*.json >"${W}/all" || die "can't join the lists"
    jq -s '[.[] | select(length > 0)]' "${W}"/parent-* >"${W}/parents"
    cat "${W}"/objects-* >"${W}/objects"
    jq -r --arg pid "${PROJECT_ID}" --arg num "${NUMBER}" --slurpfile state "${W}/state" --slurpfile parents "${W}/parents" --slurpfile objects "${W}/objects" \
      --rawfile baseline scripts/dev-baseline.txt -f scripts/lib/project-assets.jq "${W}/all" >"${W}/names" || die "can't read the asset inventory"
    while IFS=$'\t' read -r o w; do add "asset/${o}" "${w}"; done <"${W}/names"
    ;;

  remaining)
    tf_init
    state_rows
    while IFS=$'\t' read -r a _; do add "tf/${a}"; done <"${W}/rows"
    billable names
    registries; each schema-registry
    ;;
esac

printf 'project\tPROJECT_ID\n' >>"${OUT}"
sort -u "${OUT}" | sed -e "s/${PROJECT_ID}/PROJECT_ID/g" -e "s/${NUMBER}/PROJECT_NUMBER/g"
