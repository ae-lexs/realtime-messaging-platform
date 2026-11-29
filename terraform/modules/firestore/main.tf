# Firestore in native mode — the identity & membership tier (ADR-021 Decision A,
# ADR-023 "Firestore model"). It holds users, chats, memberships and sessions:
# read-mostly document state that needs no cross-entity transaction.
#
# Firestore is serverless and scales to zero, so unlike the Postgres primary or
# the Kafka cluster it carries no idle cost between deploy-and-destroy cycles.
resource "google_firestore_database" "main" {
  project     = var.project_id
  name        = var.name_prefix
  location_id = var.region
  type        = "FIRESTORE_NATIVE"

  # Both are required for the mandatory end-of-session destroy to work, and
  # neither defaults to what this project needs: `deletion_policy` defaults to
  # ABANDON, which leaves the database (and its data) behind after
  # `terraform destroy` while reporting success — the same trap as GKE's
  # deletion_protection in M0.2.
  delete_protection_state = "DELETE_PROTECTION_DISABLED"
  deletion_policy         = "DELETE"
}

# TTL policy on sessions.expires_at (ADR-023): Firestore expires session
# documents natively, so there is no sweeper on this side of the split — the
# opposite of Postgres, where idempotency_keys and outbox need pg_cron.
#
# TTL is garbage collection, NOT the correctness gate. Firestore deletes within
# ~24h of expires_at, so an expired session stays readable for up to a day; the
# auth service must check expires_at in code on every read (ADR-023
# application-enforced invariant, implemented as SessionDoc.IsExpired).
resource "google_firestore_field" "sessions_ttl" {
  project    = var.project_id
  database   = google_firestore_database.main.name
  collection = "sessions"
  field      = "expires_at"

  ttl_config {}

  # Disables the built-in single-field indexes for `expires_at` ONLY. A
  # monotonically increasing timestamp is a poor index (hotspot on write) and
  # nothing queries by it. Do NOT copy this onto user_id: ADR-023's
  # `where('user_id','==',u)` depends on that field's automatic index.
  index_config {}
}

# TTL policy on otp_requests.expires_at (ADR-023 v1.2). Without it the
# collection grows without bound: OTPs are high-churn, one document per request,
# and nothing in the application ever deletes one — a consumed record is kept as
# `verified` precisely so a replay is refused rather than read as never-issued.
#
# It is garbage collection and nothing more, and the gap is wider here than for
# sessions: the credential is valid for five minutes while Firestore collects
# within ~24 hours, so an expired OTP stays readable for most of a day. Both
# OTPRequests.Create and the verify path therefore gate on expires_at in code
# (firestore.OTPRequestDoc.IsExpired). Removing this policy would cost storage,
# not correctness — which is exactly why its absence is easy to miss.
resource "google_firestore_field" "otp_requests_ttl" {
  project    = var.project_id
  database   = google_firestore_database.main.name
  collection = "otp_requests"
  field      = "expires_at"

  ttl_config {}

  # Same reasoning as sessions: nothing queries OTPs by expiry — they are
  # addressed by phone hash — so the automatic indexes on this monotonic
  # timestamp are pure write cost.
  index_config {}
}

# TTL policy on rest_idempotency_keys.expires_at (ADR-006 §10.4, M1.4). One
# document per Idempotency-Key a client sends to CreateChat or AddMember,
# expiring 24 hours after first use; nothing in the application deletes one.
#
# Garbage collection only, like the two above: an expired key stays readable
# until Firestore collects it (typically within 24 hours), so the transaction
# treats a key past expires_at as absent and overwrites it
# (firestore.DecideIdempotencyKey). Each TTL field adds about 6 minutes of field
# deletion to `terraform destroy` unless removed from state first
# (docs/artifacts/evidence/m1.1-teardown.log).
resource "google_firestore_field" "rest_idempotency_keys_ttl" {
  project    = var.project_id
  database   = google_firestore_database.main.name
  collection = "rest_idempotency_keys"
  field      = "expires_at"

  ttl_config {}

  # Keys are addressed by their hashed document ID and never queried by
  # expiry, so the automatic indexes on this monotonic timestamp are pure
  # write cost.
  index_config {}
}
