#!/usr/bin/env bash
# Tear down everything M0.2 stood up — the mandatory end-of-session step
# (ADR-021 Deployment Req 4). Deletes the k8s namespace first (so the external
# load balancer is released before the VPC is destroyed), then terraform destroy.
#
# Usage:
#   PROJECT_ID=my-project BILLING_ACCOUNT_ID=XXXXXX-XXXXXX-XXXXXX \
#     [REGION=us-central1] scripts/teardown.sh
set -euo pipefail

: "${PROJECT_ID:?set PROJECT_ID}"
: "${BILLING_ACCOUNT_ID:?set BILLING_ACCOUNT_ID}"
REGION="${REGION:-us-central1}"
BUCKET="${TF_STATE_BUCKET:-${PROJECT_ID}-tf-state}"
ENV_DIR="terraform/environments/dev"

tb() { docker compose run --rm -T toolbox "$@"; }

# 1. Delete workloads + Ingress so the LB and its forwarding rules are released.
#    Waiting on the namespace lets the Ingress finalizer clean up the LB first;
#    an orphaned LB would otherwise block VPC/subnet destruction.
echo "==> deleting namespace messaging (releases the external load balancer)"
tb kubectl delete namespace messaging --ignore-not-found=true --wait=true || true

# 2. Delete the schema registry. Terraform does not own it (no resource exists),
#    and it must go before its Kafka cluster does.
REGION="${REGION}" PROJECT_ID="${PROJECT_ID}" ./scripts/schema.sh delete

# 3. Destroy the infrastructure.
echo "==> terraform destroy"
tb terraform -chdir="${ENV_DIR}" init -input=false -reconfigure \
  -backend-config="bucket=${BUCKET}" -backend-config="prefix=dev"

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

echo "==> Torn down. Verify zero billable resources in the GCP console."
