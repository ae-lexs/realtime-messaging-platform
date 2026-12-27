#!/usr/bin/env bash
# Tear down everything M0.2 stood up — the mandatory end-of-session step
# (ADR-021 Deployment Req 4). Deletes the k8s namespace first (so the external
# load balancer is released before the VPC is destroyed), then terraform destroy.
#
# Usage:
#   PROJECT_ID=my-project BILLING_ACCOUNT_ID=XXXXXX-XXXXXX-XXXXXX \
#     [REGION=us-central1] [DEPLOY_WINDOW=<id>] scripts/teardown.sh
#
# With DEPLOY_WINDOW, the way the factory's timer runs it with nobody there
# (ai-software-factory#267), it first checks that the window made what it is
# about to delete: the stamp in the Terraform state, the cluster's label and the
# namespace's. Anything else stops it with nothing deleted. By hand, without it,
# it tears down whatever is in the state.
set -euo pipefail

: "${PROJECT_ID:?set PROJECT_ID}"
: "${BILLING_ACCOUNT_ID:?set BILLING_ACCOUNT_ID}"
REGION="${REGION:-us-central1}"
BUCKET="${TF_STATE_BUCKET:-${PROJECT_ID}-tf-state}"
ENV_DIR="terraform/environments/dev"

tb() { docker compose run --rm -T toolbox "$@"; }

echo "==> terraform init"
tb terraform -chdir="${ENV_DIR}" init -input=false -reconfigure \
  -backend-config="bucket=${BUCKET}" -backend-config="prefix=dev"

# 1. Delete workloads + Ingress so the LB and its forwarding rules are released.
#    Waiting on the namespace lets the Ingress finalizer clean up the LB first;
#    an orphaned LB would otherwise block VPC/subnet destruction.
#    Only in this environment's own cluster (#159): the one in the Terraform
#    state, by a context named for it, never whatever kubectl points at. The name
#    comes from the resource, not from an output: a destroy that dies partway can
#    remove the outputs and leave the cluster. With no cluster in the state (a
#    deploy that died early, a second teardown) there is no namespace to delete.
#    A failure stops the teardown, which can run again.
STATE="$(tb terraform -chdir="${ENV_DIR}" show -json)"
CLUSTER="$(tb jq -r 'def res: (.resources // [])[], ((.child_modules // [])[] | res);
  [(.values.root_module // {}) | res | select(.mode == "managed" and .type == "google_container_cluster") | .values.name] | join(" ")' <<<"${STATE}" | tr -d '\r')"
if [[ "${CLUSTER}" == *" "* ]]; then echo "teardown: more than one cluster in the state: ${CLUSTER}" >&2; exit 1; fi
DEPLOY_WINDOW="${DEPLOY_WINDOW:-}"
not_ours() { echo "teardown: nothing was deleted: $1 has the window '${2:-none}', not ${DEPLOY_WINDOW}" >&2; exit 1; }
if [[ -n "${DEPLOY_WINDOW}" ]]; then
  # An empty state has nothing to delete and no stamp.
  STAMP="$(tb jq -r '(.values.root_module // {}) as $r | if $r == {} then "empty" else ([($r.resources // [])[] | select(.address == "terraform_data.deploy_window") | .values.input] | first // "") end' <<<"${STATE}" | tr -d '\r')"
  [[ "${STAMP}" == empty || "${STAMP}" == "${DEPLOY_WINDOW}" ]] || not_ours "the Terraform state" "${STAMP}"
fi
if [[ -n "${CLUSTER}" ]]; then
  # gcloud exits 0 with a warning when a zone didn't answer: "not there" and
  # "can't tell" must not look alike, so its stderr is read too.
  RUNNING="$(tb gcloud container clusters list --project "${PROJECT_ID}" --quiet --format='value(name)' 2>&1)" || { printf '%s\n' "${RUNNING}" >&2; exit 1; }
  RUNNING="$(tr -d '\r' <<<"${RUNNING}")"
  if grep -qiE 'did not respond|may be incomplete|unreachable' <<<"${RUNNING}"; then
    printf 'teardown: the list of clusters is incomplete, so nothing is destroyed:\n%s\n' "${RUNNING}" >&2; exit 1
  fi
  if grep -qxF -- "${CLUSTER}" <<<"${RUNNING}"; then
    if [[ -n "${DEPLOY_WINDOW}" ]]; then
      HAS="$(tb gcloud container clusters describe "${CLUSTER}" --region "${REGION}" --project "${PROJECT_ID}" --quiet --format='value(resourceLabels.deploy-window)' | tr -d '\r')"
      [[ "${HAS}" == "${DEPLOY_WINDOW}" ]] || not_ours "cluster ${CLUSTER}" "${HAS}"
    fi
    tb gcloud container clusters get-credentials "${CLUSTER}" --region "${REGION}" --project "${PROJECT_ID}"
    if [[ -n "${DEPLOY_WINDOW}" ]]; then
      HAS="$(tb kubectl --context "gke_${PROJECT_ID}_${REGION}_${CLUSTER}" get namespace messaging --ignore-not-found=true -o json)"
      if [[ -n "${HAS}" ]]; then
        HAS="$(tb jq -r '.metadata.labels["deploy-window"] // ""' <<<"${HAS}" | tr -d '\r')"
        [[ "${HAS}" == "${DEPLOY_WINDOW}" ]] || not_ours "namespace messaging" "${HAS}"
      fi
    fi
    echo "==> deleting namespace messaging in ${CLUSTER} (releases the external load balancer)"
    tb kubectl --context "gke_${PROJECT_ID}_${REGION}_${CLUSTER}" delete namespace messaging --ignore-not-found=true --wait=true
  else
    echo "==> ${CLUSTER} is in the state and not in the project (an earlier teardown stopped partway): no namespace to delete"
  fi
else
  echo "==> no cluster in the state: no namespace to delete"
fi

# 2. Delete the schema registry. Terraform does not own it (no resource exists),
#    and it must go before its Kafka cluster does.
REGION="${REGION}" PROJECT_ID="${PROJECT_ID}" ./scripts/schema.sh delete

# 3. Destroy the infrastructure.
echo "==> terraform destroy"

# 3a. Drop the Firestore TTL fields from state before destroy. Destroying a
#     google_firestore_field deletes the field configuration, about 6 minutes
#     each; destroying the database already removes it. Measured in
#     docs/artifacts/evidence/m1.1-teardown.log: with the TTL fields removed
#     from state, destroy still deleted the database and left nothing billable.
#     A field not in state (a partial deploy) is skipped.
for ttl in sessions_ttl otp_requests_ttl rest_idempotency_keys_ttl; do
  addr="module.firestore.google_firestore_field.${ttl}"
  if tb terraform -chdir="${ENV_DIR}" state list "${addr}" 2>/dev/null | grep -q .; then
    echo "==> terraform state rm ${addr}"
    tb terraform -chdir="${ENV_DIR}" state rm "${addr}"
  fi
done
tb terraform -chdir="${ENV_DIR}" destroy -input=false -auto-approve \
  -var="project_id=${PROJECT_ID}" \
  -var="billing_account_id=${BILLING_ACCOUNT_ID}" \
  -var="region=${REGION}"

echo "==> Torn down. Prove nothing billable is left: scripts/env-inventory.sh remaining (no output)."
