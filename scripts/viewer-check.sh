#!/usr/bin/env bash
# The viewer-account live checks (#38's factory-readonly read/deny test; #37's
# deferred live check). Runs INSIDE the toolbox with
# CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT set, so every token gcloud mints
# here belongs to the viewer account. Its own data: DOC is a document written
# for this check only, and the write target is a fresh path that never exists.
#
#   1. the minted token's account is the viewer, not the operator (#37, #56 item 4)
#   2. an impersonated Firestore read of DOC succeeds (200)
#   3. a Firestore write with the same token is refused (403 PERMISSION_DENIED)
#   4. testIamPermissions as the viewer: what it holds (Trace included; the
#      custom read-only Trace role, ai-software-factory#36, is not done)
set -euo pipefail
: "${PROJECT_ID:?}" "${VIEWER:?}" "${DOC:?collection/id to read}"
DATABASE="${FIRESTORE_DATABASE:-messaging-dev}"
FS="https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/${DATABASE}/documents"
fail() { echo "❌ $*" >&2; exit 1; }
ok() { echo "   ✅ $*"; }

[[ "${CLOUDSDK_AUTH_IMPERSONATE_SERVICE_ACCOUNT:-}" == "${VIEWER}" ]] || fail "impersonation not set; nothing was read"
TOKEN="$(gcloud auth print-access-token 2>/dev/null)"

echo "==> 1. whose token is it?"
email="$(curl -sS "https://oauth2.googleapis.com/tokeninfo?access_token=${TOKEN}" | jq -r '.email // .error_description')"
echo "   tokeninfo.email = ${email%%@*}@<project>.iam.gserviceaccount.com"
[[ "${email}" == "${VIEWER}" ]] || fail "the minted token is not the viewer's"
ok "the token belongs to the viewer account"

echo "==> 2. impersonated read of the check's document"
code="$(curl -sS -o /tmp/v-read.json -w '%{http_code}' -H "Authorization: Bearer ${TOKEN}" "${FS}/${DOC}")"
echo "   GET documents/<collection>/<id> -> ${code}; fields: $(jq -c '.fields | keys? // .error.status' /tmp/v-read.json)"
[[ "${code}" == "200" ]] || fail "read returned ${code}"
ok "read succeeds"

echo "==> 3. write with the same token"
target="viewer_check_writes/$(cat /proc/sys/kernel/random/uuid)"
code="$(curl -sS -o /tmp/v-write.json -w '%{http_code}' -X PATCH -H "Authorization: Bearer ${TOKEN}" \
  -H 'Content-Type: application/json' "${FS}/${target}" -d '{"fields":{"probe":{"stringValue":"x"}}}')"
echo "   PATCH documents/viewer_check_writes/<new id> -> ${code} $(jq -r '.error.status // "no error"' /tmp/v-write.json)"
[[ "${code}" == "403" && "$(jq -r '.error.status' /tmp/v-write.json)" == "PERMISSION_DENIED" ]] || fail "the write was not refused"
ok "write refused: 403 PERMISSION_DENIED"

echo "==> 4. testIamPermissions as the viewer"
perms='["datastore.entities.get","datastore.entities.list","datastore.entities.create","datastore.entities.update","datastore.entities.delete","monitoring.timeSeries.list","monitoring.timeSeries.create","monitoring.dashboards.create","logging.logEntries.list","logging.logEntries.create","cloudtrace.traces.get","cloudtrace.traces.list","cloudtrace.traces.patch"]'
curl -sS -X POST -H "Authorization: Bearer ${TOKEN}" -H 'Content-Type: application/json' \
  "https://cloudresourcemanager.googleapis.com/v1/projects/${PROJECT_ID}:testIamPermissions" \
  -d "{\"permissions\":${perms}}" >/tmp/v-perms.json
granted="$(jq -c '.permissions // []' /tmp/v-perms.json)"
echo "   asked:   ${perms}"
echo "   granted: ${granted}"
echo "   note: ai-software-factory#36 (custom read-only Trace role) is not done; roles/cloudtrace.user is still bound, broader than intended"
echo "✅ viewer checks finished"
