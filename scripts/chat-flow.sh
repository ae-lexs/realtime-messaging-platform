#!/usr/bin/env bash
# The M1.3 flow gate. Runs INSIDE the toolbox container (invoked by
# scripts/chat.sh flow), because the port-forward and the requests that use it
# must share a network namespace.
#
# #27 shipped three RPCs — CreateChat, GetChat, ListChats — as unit tests
# against fakes only (the PR's own "Not done" section: "Not yet run against
# live infrastructure"). This is that run. It drives the deployed ChatMgmt
# through registration (reusing the M1.2 OTP flow to get real bearer tokens,
# since every chat route is authenticated) and then:
#
#   - create a direct chat, and replay the same create to prove idempotency
#     (CreateChatResponse.is_existing)
#   - read it back as a member, with my_membership populated
#   - the two refusals AuthenticatedChatServer and ChatService exist to
#     produce: a non-member reading a real chat (403, ErrNotMember) versus a
#     member reading a chat that doesn't exist (404, ErrNotFound) — the PR's
#     stated reason these must stay distinct
#   - list chats and find it
#   - an unauthenticated call, to prove the decorator is actually on the wire
#     and not just in the unit tests
set -euo pipefail

NAMESPACE="${NAMESPACE:-messaging}"
PHONE_A="${PHONE_A:?set PHONE_A}"
PHONE_B="${PHONE_B:?set PHONE_B}"
PHONE_C="${PHONE_C:?set PHONE_C}"
PORT="${PORT:-18084}"
BASE="http://127.0.0.1:${PORT}/v1"

fail() { echo "❌ $*" >&2; exit 1; }
ok() { echo "   ✅ $*"; }

# ---------------------------------------------------------------------------
# Port-forward
# ---------------------------------------------------------------------------

echo "==> port-forwarding svc/chatmgmt"
kubectl -n "${NAMESPACE}" port-forward svc/chatmgmt "${PORT}:80" >/tmp/port-forward-chat.log 2>&1 &
PF_PID=$!
trap 'kill "${PF_PID}" 2>/dev/null || true' EXIT

for _ in $(seq 1 30); do
  if curl -fsS "http://127.0.0.1:${PORT}/healthz" >/dev/null 2>&1; then
    break
  fi
  sleep 1
done
curl -fsS "http://127.0.0.1:${PORT}/healthz" >/dev/null || fail "port-forward never became reachable"
ok "port-forward up"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

req() {
  local method="$1" path="$2" body="${3:-}"
  shift 3
  if [[ -n "${body}" ]]; then
    curl -sS -o /tmp/chat-response.json -w '%{http_code}' \
      -X "${method}" "${BASE}${path}" \
      -H 'Content-Type: application/json' "$@" -d "${body}"
  else
    curl -sS -o /tmp/chat-response.json -w '%{http_code}' \
      -X "${method}" "${BASE}${path}" "$@"
  fi
}

# field reads one JSON field. See scripts/auth-flow.sh on why `//` fallbacks
# between camel/snake spellings are avoided — jq treats `false` as empty.
field() { jq -r "$1" /tmp/chat-response.json; }

# The OTP comes from the pod log. LogSMSProvider masks the phone (last 4
# digits), and the newest delivery line may be an earlier request's, so
# register marks the log before the request and waits for a new line for this
# phone after it (scripts/lib/otp.sh, #144).
# shellcheck source=scripts/lib/otp.sh
. "${BASH_SOURCE%/*}/lib/otp.sh"

# register <phone> <device> — the M1.2 flow, trimmed to what M1.3 needs: a
# real access token and the registered user_id. Echoes "user_id access_token".
register() {
  local phone="$1" device="$2"
  local code mark
  mark="$(otp_mark "${phone}")" || fail "could not read the chatmgmt log before requesting an OTP for ${phone}"
  code="$(req POST /auth/otp/request "{\"phone_number\":\"${phone}\"}")"
  [[ "${code}" == "200" ]] || fail "request-otp(${phone}) returned ${code}: $(cat /tmp/chat-response.json)"
  local otp
  otp="$(otp_wait "${phone}" "${mark}")" || fail "no OTP found in the pod log for ${phone}"

  code="$(req POST /auth/otp/verify "{\"phone_number\":\"${phone}\",\"otp\":\"${otp}\",\"device_id\":\"${device}\"}")"
  [[ "${code}" == "200" ]] || fail "verify-otp(${phone}) returned ${code}: $(cat /tmp/chat-response.json)"
  local user_id access_token
  user_id="$(field '.user.userId')"
  access_token="$(field '.accessToken')"
  [[ -n "${user_id}" && "${user_id}" != "null" ]] || fail "no user_id for ${phone}"
  echo "${user_id} ${access_token}"
}

# ---------------------------------------------------------------------------
# 1. Register three users
# ---------------------------------------------------------------------------

echo "==> 1. register three users"
U="$(register "${PHONE_A}" flow-a)"   # an assignment, so set -e stops on a failed registration
read -r USER_A TOKEN_A <<<"${U}"
ok "user A registered (${USER_A})"
U="$(register "${PHONE_B}" flow-b)"   # an assignment, so set -e stops on a failed registration
read -r USER_B TOKEN_B <<<"${U}"
ok "user B registered (${USER_B})"
U="$(register "${PHONE_C}" flow-c)"   # an assignment, so set -e stops on a failed registration
read -r USER_C TOKEN_C <<<"${U}"
ok "user C registered (${USER_C}, not a member of anything A creates)"

# ---------------------------------------------------------------------------
# 2. Create a direct chat, A -> B
# ---------------------------------------------------------------------------

echo "==> 2. create a direct chat (A, B)"
code="$(req POST /chats \
  "{\"chatType\":\"CHAT_TYPE_DIRECT\",\"memberIds\":[\"${USER_B}\"]}" \
  -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "200" || "${code}" == "201" ]] || fail "create-chat returned ${code}: $(cat /tmp/chat-response.json)"
CHAT_ID="$(field '.chat.chatId')"
[[ -n "${CHAT_ID}" && "${CHAT_ID}" != "null" ]] || fail "no chat_id in create-chat response"
[[ "$(field '.chat.chatType')" == "CHAT_TYPE_DIRECT" ]] || fail "chat_type mismatch: $(field '.chat.chatType')"
[[ "$(field '.members | length')" == "2" ]] || fail "expected 2 members, got $(field '.members | length')"
[[ "$(field '.isExisting')" == "false" ]] || fail "expected is_existing=false on first create"
ok "direct chat created (${CHAT_ID}), HTTP ${code}"

# ---------------------------------------------------------------------------
# 3. Replay the same create — must return the same chat, not a duplicate
# ---------------------------------------------------------------------------

echo "==> 3. replay create-chat for the same pair"
code="$(req POST /chats \
  "{\"chatType\":\"CHAT_TYPE_DIRECT\",\"memberIds\":[\"${USER_B}\"]}" \
  -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "200" ]] || fail "replayed create-chat returned ${code}, expected 200: $(cat /tmp/chat-response.json)"
[[ "$(field '.chat.chatId')" == "${CHAT_ID}" ]] || fail "replay returned a different chat_id — pair uniqueness did not hold"
[[ "$(field '.isExisting')" == "true" ]] || fail "expected is_existing=true on replay"
ok "same chat returned, is_existing=true"
# The proto comment on CreateChatResponse.is_existing claims REST also sets
# X-Idempotent-Replay: true on this path. It doesn't — grep the codebase and
# the header is set nowhere. Documented separately; not re-asserted as a
# failure here so this gate measures what ships, not what the comment intends.

# ---------------------------------------------------------------------------
# 4. Read it back as a member
# ---------------------------------------------------------------------------

echo "==> 4. get-chat as a member (B)"
code="$(req GET "/chats/${CHAT_ID}" "" -H "Authorization: Bearer ${TOKEN_B}")"
[[ "${code}" == "200" ]] || fail "get-chat(member) returned ${code}: $(cat /tmp/chat-response.json)"
[[ "$(field '.chat.chatId')" == "${CHAT_ID}" ]] || fail "get-chat returned the wrong chat"
[[ "$(field '.myMembership.userId')" == "${USER_B}" ]] || fail "my_membership.user_id is not the caller"
ok "member read succeeds, my_membership resolves to the caller"

# ---------------------------------------------------------------------------
# 5. The not-member / not-found distinction
# ---------------------------------------------------------------------------

echo "==> 5a. get-chat as a non-member (C) on a real chat -> 403 NOT_MEMBER"
code="$(req GET "/chats/${CHAT_ID}" "" -H "Authorization: Bearer ${TOKEN_C}")"
[[ "${code}" == "403" ]] || fail "expected 403 for a non-member, got ${code}: $(cat /tmp/chat-response.json)"
# The body is ADR-006 §1.5's envelope: the error catalogue's string code in
# error.code (#76). Both 403s share one status; only error.code tells a
# non-member from a member without the right.
[[ "$(field '.error.code')" == "NOT_MEMBER" ]] \
  || fail "expected error.code NOT_MEMBER for a non-member, got: $(cat /tmp/chat-response.json)"
ok "non-member refused with 403, error.code NOT_MEMBER"
# #77 (T5 of #44, contract): the envelope is the whole body; grpc-gateway's
# top-level code, message and details are gone (measurement 5).
[[ "$(jq -c 'keys' /tmp/chat-response.json)" == '["error"]' ]] \
  || fail "expected the body to be exactly {\"error\": ...}, got: $(cat /tmp/chat-response.json)"
ok "the 403 body is exactly the envelope, no top-level code"

echo "==> 5b. get-chat on a chat that does not exist -> 404 NOT_FOUND"
code="$(req GET "/chats/00000000-0000-0000-0000-000000000000" "" -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "404" ]] || fail "expected 404 for a missing chat, got ${code}: $(cat /tmp/chat-response.json)"
ok "missing chat answers 404, distinct from the non-member's 403"

# ---------------------------------------------------------------------------
# 6. List chats
# ---------------------------------------------------------------------------

echo "==> 6. list-chats as A"
code="$(req GET "/chats" "" -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "200" ]] || fail "list-chats returned ${code}: $(cat /tmp/chat-response.json)"
FOUND="$(jq -r --arg id "${CHAT_ID}" '[.items[]?.chatId] | index($id) != null' /tmp/chat-response.json)"
[[ "${FOUND}" == "true" ]] || fail "created chat not present in list-chats"
ok "list-chats includes the created chat"
# ADR-006 §4.2: each item carries the caller's own membership and, for a
# direct chat, the other participant.
ITEM="$(jq -c --arg id "${CHAT_ID}" '.items[] | select(.chatId == $id)' /tmp/chat-response.json)"
[[ "$(jq -r '.myMembership.role' <<<"${ITEM}")" == "MEMBER_ROLE_MEMBER" ]] \
  || fail "list-chats item lacks my_membership: ${ITEM}"
[[ "$(jq -r '.otherMember.userId' <<<"${ITEM}")" == "${USER_B}" ]] \
  || fail "list-chats direct item does not name B as other_member: ${ITEM}"
ok "list-chats item carries my_membership and other_member (B)"

# ---------------------------------------------------------------------------
# 7. Unauthenticated call — proves the decorator is on the wire, not just
#    covered by the unit tests
# ---------------------------------------------------------------------------

echo "==> 7. unauthenticated create-chat -> 401"
code="$(req POST /chats "{\"chatType\":\"CHAT_TYPE_DIRECT\",\"memberIds\":[\"${USER_B}\"]}")"
[[ "${code}" == "401" ]] || fail "expected 401 unauthenticated, got ${code}: $(cat /tmp/chat-response.json)"
ok "unauthenticated request refused"

# ---------------------------------------------------------------------------
# 8. The membership-mutation RPCs (UpdateChat, AddMember, UpdateMemberRole,
#    MuteChat/UnmuteChat, LeaveChat, RemoveMember) — the second half of
#    M1.3's service layer, added after the flow gate's first version. Unit
#    tests cover the authorization matrix against fakes; this exercises the
#    same matrix over the real wire, through the real decorator, against a
#    real deployed pod.
#    A first creation (CreateChat, AddMember) answers 201 Created (ADR-006
#    §4.1, §4.5; since M1.4). These calls send no Idempotency-Key, so the
#    replay status, 200, cannot occur here (#134).
# ---------------------------------------------------------------------------

echo "==> 8. create a group chat (A owner, B member)"
code="$(req POST /chats \
  "{\"chatType\":\"CHAT_TYPE_GROUP\",\"name\":\"flow-gate-group\",\"memberIds\":[\"${USER_B}\"]}" \
  -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "201" ]] || fail "create-group returned ${code}, expected 201: $(cat /tmp/chat-response.json)"
GROUP_ID="$(field '.chat.chatId')"
ok "group chat created (${GROUP_ID})"

echo "==> 8a. add-member: owner grants C membership -> allowed"
code="$(req POST "/chats/${GROUP_ID}/members" \
  "{\"userId\":\"${USER_C}\",\"role\":\"MEMBER_ROLE_MEMBER\"}" -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "201" ]] || fail "owner add-member returned ${code}, expected 201: $(cat /tmp/chat-response.json)"
ok "owner added C as a member"

echo "==> 8b. add-member: a plain member (B) tries to add -> 403 PERMISSION_DENIED"
code="$(req POST "/chats/${GROUP_ID}/members" \
  "{\"userId\":\"${USER_C}\",\"role\":\"MEMBER_ROLE_MEMBER\"}" -H "Authorization: Bearer ${TOKEN_B}")"
[[ "${code}" == "403" ]] || fail "expected 403 for a member adding, got ${code}: $(cat /tmp/chat-response.json)"
# #76: the same 403 status as 5a, told apart by error.code (see 5a).
[[ "$(field '.error.code')" == "PERMISSION_DENIED" ]] \
  || fail "expected error.code PERMISSION_DENIED for a member adding, got: $(cat /tmp/chat-response.json)"
ok "member refused the right to add, error.code PERMISSION_DENIED"

echo "==> 8c. update-member-role: owner promotes C to admin -> allowed"
code="$(req PATCH "/chats/${GROUP_ID}/members/${USER_C}" \
  "{\"role\":\"MEMBER_ROLE_ADMIN\"}" -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "200" ]] || fail "owner promote returned ${code}: $(cat /tmp/chat-response.json)"
[[ "$(field '.member.role')" == "MEMBER_ROLE_ADMIN" ]] || fail "C was not promoted to admin"
ok "C promoted to admin by the owner"

echo "==> 8d. add-member: the new admin (C) grants a plain member -> allowed"
NEW_MEMBER="$(cat /proc/sys/kernel/random/uuid)"
code="$(req POST "/chats/${GROUP_ID}/members" \
  "{\"userId\":\"${NEW_MEMBER}\",\"role\":\"MEMBER_ROLE_MEMBER\"}" -H "Authorization: Bearer ${TOKEN_C}")"
[[ "${code}" == "201" ]] || fail "admin add-member returned ${code}, expected 201: $(cat /tmp/chat-response.json)"
ok "admin C added a plain member"

echo "==> 8e. add-member: the admin (C) tries to grant ADMIN -> 403"
code="$(req POST "/chats/${GROUP_ID}/members" \
  "{\"userId\":\"${USER_B}\",\"role\":\"MEMBER_ROLE_ADMIN\"}" -H "Authorization: Bearer ${TOKEN_C}")"
[[ "${code}" == "403" ]] || fail "expected 403 for an admin granting admin, got ${code}: $(cat /tmp/chat-response.json)"
ok "admin refused the right to grant admin — a second path to a privilege UpdateMemberRole restricts to the owner"

echo "==> 8f. update-chat: owner renames -> allowed; a member -> 403"
code="$(req PATCH "/chats/${GROUP_ID}" "{\"name\":\"renamed-by-owner\"}" -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "200" ]] || fail "owner rename returned ${code}: $(cat /tmp/chat-response.json)"
[[ "$(field '.chat.name')" == "renamed-by-owner" ]] || fail "chat name did not change"
code="$(req PATCH "/chats/${GROUP_ID}" "{\"name\":\"renamed-by-member\"}" -H "Authorization: Bearer ${TOKEN_B}")"
[[ "${code}" == "403" ]] || fail "expected 403 for a member renaming, got ${code}: $(cat /tmp/chat-response.json)"
ok "owner renamed; a plain member was refused"

echo "==> 8g. mute + unmute: a member's own state, allowed regardless of role"
code="$(req POST "/chats/${GROUP_ID}/mute" "{\"durationHours\":24}" -H "Authorization: Bearer ${TOKEN_B}")"
[[ "${code}" == "200" ]] || fail "mute returned ${code}: $(cat /tmp/chat-response.json)"
[[ "$(field '.mutedUntil')" != "null" ]] || fail "expected a mutedUntil timestamp for a timed mute"
code="$(req POST "/chats/${GROUP_ID}/unmute" "" -H "Authorization: Bearer ${TOKEN_B}")"
[[ "${code}" == "200" ]] || fail "unmute returned ${code}: $(cat /tmp/chat-response.json)"
ok "member muted, then unmuted, their own chat"

echo "==> 8h. leave: a member may leave -> allowed; the owner may not -> 400"
code="$(req POST "/chats/${GROUP_ID}/leave" "" -H "Authorization: Bearer ${TOKEN_B}")"
[[ "${code}" == "200" ]] || fail "member leave returned ${code}: $(cat /tmp/chat-response.json)"
code="$(req POST "/chats/${GROUP_ID}/leave" "" -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "400" ]] || fail "expected 400 for the owner leaving, got ${code}: $(cat /tmp/chat-response.json)"
ok "member left; the owner was refused (ownership transfer is out of scope for the MVP)"

echo "==> 8i. remove-member: owner removes the admin (C) -> allowed"
code="$(req DELETE "/chats/${GROUP_ID}/members/${USER_C}" "" -H "Authorization: Bearer ${TOKEN_A}")"
[[ "${code}" == "200" ]] || fail "owner remove returned ${code}: $(cat /tmp/chat-response.json)"
ok "owner removed the admin"

echo
echo "✅ M1.3 flow gate passed: register -> create (+ idempotent replay) -> read -> not-member/not-found -> list -> unauthenticated refusal -> membership-mutation authorization matrix"
