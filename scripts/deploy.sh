#!/usr/bin/env bash
# Deploy the base infrastructure + four health services to GKE (M0.2).
#
# gcloud/terraform/kubectl run in the toolbox container; docker build/push runs
# on the host daemon (authenticated with a short-lived token from the toolbox).
# Authenticate first with: make gcp-auth, and bootstrap state once with:
# make gcp-bootstrap-state.
#
# This is the first cloud spend (ADR-021 Deployment Req 4). Always tear down at
# end of session with: make teardown.
#
# Usage:
#   PROJECT_ID=my-project BILLING_ACCOUNT_ID=XXXXXX-XXXXXX-XXXXXX \
#     [REGION=us-central1] [IMAGE_TAG=<tag>] [DEPLOY_WINDOW=<id>] scripts/deploy.sh
#
# DEPLOY_WINDOW is the paid window this deploy belongs to (ai-software-factory#267).
# Everything made here carries it from its creation: the label deploy-window on
# what takes labels, and a stamp in the Terraform state for what doesn't. The
# unattended teardown destroys nothing that lacks it. Lowercase letters and digits.
set -euo pipefail

: "${PROJECT_ID:?set PROJECT_ID}"
: "${BILLING_ACCOUNT_ID:?set BILLING_ACCOUNT_ID}"
REGION="${REGION:-us-central1}"
BUCKET="${TF_STATE_BUCKET:-${PROJECT_ID}-tf-state}"
TAG="${IMAGE_TAG:-$(git rev-parse --short HEAD)}"
ENV_DIR="terraform/environments/dev"
DEPLOY_WINDOW="${DEPLOY_WINDOW:-}"
if [[ ! "${DEPLOY_WINDOW}" =~ ^[0-9a-z]{0,63}$ ]]; then echo "deploy: DEPLOY_WINDOW takes lowercase letters and digits only" >&2; exit 2; fi
# Kubernetes objects on their way to the cluster get the label too; "cat" is none.
LABEL="cat"; if [[ -n "${DEPLOY_WINDOW}" ]]; then LABEL="kubectl label --local -f - deploy-window=${DEPLOY_WINDOW} -o json"; fi

tb() { docker compose run --rm -T toolbox "$@"; }

# 0. Generate the Go proto stubs. gen/ is not committed and every image build
#    compiles against it, so without this a fresh worktree fails at step 4,
#    after terraform has applied (#145). Before any cloud step, and always:
#    buf generate --clean deletes gen/ first, so no stub from a proto since
#    removed or renamed is built either.
echo "==> generate proto stubs (gen/)"
./scripts/proto-gen.sh || {
  echo "deploy: stopped before any cloud step: the generated Go code (gen/) could not be produced; see above" >&2
  exit 1
}

# 1. Restrict the GKE control plane to the operator's current public IP.
OPERATOR_IP="$(curl -fsS https://api.ipify.org | tr -d '[:space:]')"
CIDR_VAR="master_authorized_cidr_blocks=[{cidr_block=\"${OPERATOR_IP}/32\",display_name=\"operator\"}]"
echo "==> Control plane will allow ${OPERATOR_IP}/32"

# 2. Provision infrastructure.
echo "==> terraform init + apply"
tb terraform -chdir="${ENV_DIR}" init -input=false -reconfigure \
  -backend-config="bucket=${BUCKET}" -backend-config="prefix=dev"
# A window's deploy starts from nothing, or goes on with its own: an apply over
# what another one left would put this window's label on it.
if [[ -n "${DEPLOY_WINDOW}" ]]; then
  STATE="$(tb terraform -chdir="${ENV_DIR}" show -json)"
  STAMP="$(tb jq -r '[(.values.root_module.resources // [])[] | select(.address == "terraform_data.deploy_window") | .values.input] as $s
    | if (.values.root_module // {}) == {} then "" elif ($s | length) == 0 or $s[0] == "" then "none" else $s[0] end' <<<"${STATE}" | tr -d '\r')"
  if [[ -n "${STAMP}" && "${STAMP}" != "${DEPLOY_WINDOW}" ]]; then
    echo "deploy: the Terraform state already holds resources (window: ${STAMP}), so this isn't window ${DEPLOY_WINDOW}'s to deploy over; run make teardown first" >&2; exit 1
  fi
fi
tb terraform -chdir="${ENV_DIR}" apply -input=false -auto-approve \
  -var="project_id=${PROJECT_ID}" \
  -var="billing_account_id=${BILLING_ACCOUNT_ID}" \
  -var="region=${REGION}" \
  -var="deploy_window=${DEPLOY_WINDOW}" \
  -var="${CIDR_VAR}"

# 3. Resolve outputs and fetch cluster credentials.
AR="$(tb terraform -chdir="${ENV_DIR}" output -raw artifact_registry_url | tr -d '[:space:]')"
CLUSTER="$(tb terraform -chdir="${ENV_DIR}" output -raw cluster_name | tr -d '[:space:]')"
FIRESTORE_DB="$(tb terraform -chdir="${ENV_DIR}" output -raw firestore_database_id | tr -d '[:space:]')"
REDIS_ADDR="$(tb terraform -chdir="${ENV_DIR}" output -raw redis_address | tr -d '[:space:]')"
CHATMGMT_SA="$(tb terraform -chdir="${ENV_DIR}" output -raw chatmgmt_service_account | tr -d '[:space:]')"
KEY_ID="$(tb terraform -chdir="${ENV_DIR}" output -raw jwt_signing_key_id | tr -d '[:space:]')"
echo "==> Artifact Registry: ${AR}"
tb gcloud container clusters get-credentials "${CLUSTER}" --region "${REGION}" --project "${PROJECT_ID}"

# 3b. Fill the auth secrets (M1.2). Terraform created them empty on purpose, so
#     no key material is in state; ChatMgmt refuses to start against an empty
#     signing key (ADR-015 signing_key_required_for_startup), which is why this
#     runs before the rollout rather than after it.
PROJECT_ID="${PROJECT_ID}" KEY_ID="${KEY_ID}" ./scripts/auth-keys.sh

# 4. Build + push the four images (host docker; token from the toolbox).
echo "==> docker login to ${REGION}-docker.pkg.dev"
tb gcloud auth print-access-token | docker login -u oauth2accesstoken --password-stdin "https://${REGION}-docker.pkg.dev"
for svc in gateway ingest fanout chatmgmt; do
  echo "==> build + push ${svc}:${TAG}"
  # GKE nodes are amd64; force the image platform so a build on an arm64 host
  # (Apple Silicon) doesn't publish an arm64-labelled manifest the nodes reject.
  docker build --platform linux/amd64 -f "docker/${svc}.Dockerfile" -t "${AR}/${svc}:${TAG}" .
  docker push "${AR}/${svc}:${TAG}"
done

# 5. Create the namespace and the Memorystore AUTH secret before the workloads.
#    The ChatMgmt pod mounts redis-auth as an env var, so a pod scheduled ahead
#    of the secret would sit in ContainerCreating until it appeared — this just
#    removes the race. The AUTH string goes from a Terraform output straight to
#    a Kubernetes secret and is never written to a manifest or an image.
echo "==> namespace + redis-auth secret"
tb sh -c "kubectl create namespace messaging --dry-run=client -o yaml | ${LABEL} | kubectl apply -f -"
REDIS_AUTH="$(tb terraform -chdir="${ENV_DIR}" output -raw redis_auth_string | tr -d '[:space:]')"
tb sh -c "kubectl -n messaging create secret generic redis-auth \
  --from-literal=password='${REDIS_AUTH}' \
  --dry-run=client -o yaml | ${LABEL} | kubectl apply -f -"
unset REDIS_AUTH

# 6. Render manifests with the real image refs and environment values, and apply.
#    The Workload Identity annotation is substituted from a Terraform output
#    rather than hardcoded: it must match the IAM binding exactly, and a
#    mismatch fails silently at runtime with PermissionDenied on every Google
#    API call.
echo "==> kubectl apply (namespace messaging)"
tb sh -c "kubectl kustomize k8s/overlays/dev \
  | sed -e 's#REGISTRY-PLACEHOLDER/gateway:latest#${AR}/gateway:${TAG}#' \
        -e 's#REGISTRY-PLACEHOLDER/ingest:latest#${AR}/ingest:${TAG}#' \
        -e 's#REGISTRY-PLACEHOLDER/fanout:latest#${AR}/fanout:${TAG}#' \
        -e 's#REGISTRY-PLACEHOLDER/chatmgmt:latest#${AR}/chatmgmt:${TAG}#' \
        -e 's#CHATMGMT-SA-PLACEHOLDER#${CHATMGMT_SA}#' \
        -e 's#PROJECT-ID-PLACEHOLDER#${PROJECT_ID}#' \
        -e 's#FIRESTORE-DATABASE-PLACEHOLDER#${FIRESTORE_DB}#' \
        -e 's#REDIS-ADDR-PLACEHOLDER#${REDIS_ADDR}#' \
  | ${LABEL} | kubectl apply -f -"

# 7. Wait for the health services to become Available.
echo "==> waiting for rollouts"
tb kubectl -n messaging wait --for=condition=Available deployment --all --timeout=300s

# 8. Publish the event schemas (M0.3). The registry is not a Terraform resource
#    — see scripts/schema.sh — so it is created and populated here, after the
#    Kafka cluster its creation depends on exists.
echo "==> schema registry"
REGION="${REGION}" PROJECT_ID="${PROJECT_ID}" ./scripts/schema.sh create
REGION="${REGION}" PROJECT_ID="${PROJECT_ID}" ./scripts/schema.sh register

echo "==> Deployed. External LB IP (may take a few minutes to populate):"
tb kubectl -n messaging get ingress gateway -o jsonpath='{.status.loadBalancer.ingress[0].ip}' || true
echo
echo "==> Remember to tear down at end of session: make teardown"
