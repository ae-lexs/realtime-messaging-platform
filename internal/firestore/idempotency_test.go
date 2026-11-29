package firestore_test

import (
	"encoding/hex"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/aelexs/realtime-messaging-platform/internal/firestore"
)

const (
	createChat = "/messaging.v1.ChatMgmtService/CreateChat"
	addMember  = "/messaging.v1.ChatMgmtService/AddMember"
	userA      = "6bf36d1c-ae83-4b54-9cd3-d02b2d138e38"
	userB      = "af723763-e265-4804-b331-c49382af06b5"
	idemA       = "9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b14"
	idemB       = "3d8a1f20-5c6e-4b7a-9d0f-1e2c3b4a5d6e"
)

// TestIdempotencyKeyDocID covers ADR-006 §10.4's document ID: lowercase hex
// SHA-256 of user_id ‖ 0x00 ‖ method ‖ 0x00 ‖ key.
func TestIdempotencyKeyDocID(t *testing.T) {
	id := firestore.IdempotencyKeyDocID(userA, createChat, idemA)

	t.Run("64 lowercase hex characters", func(t *testing.T) {
		require.Len(t, id, 64)
		_, err := hex.DecodeString(id)
		require.NoError(t, err)
		assert.Regexp(t, "^[0-9a-f]{64}$", id)
	})

	t.Run("deterministic", func(t *testing.T) {
		assert.Equal(t, id, firestore.IdempotencyKeyDocID(userA, createChat, idemA))
	})

	t.Run("scoped per user, per method, per key", func(t *testing.T) {
		assert.NotEqual(t, id, firestore.IdempotencyKeyDocID(userB, createChat, idemA), "user")
		assert.NotEqual(t, id, firestore.IdempotencyKeyDocID(userA, addMember, idemA), "method")
		assert.NotEqual(t, id, firestore.IdempotencyKeyDocID(userA, createChat, idemB), "key")
	})

	t.Run("the separators keep components from running together", func(t *testing.T) {
		assert.NotEqual(t,
			firestore.IdempotencyKeyDocID("ab", "c", "k"),
			firestore.IdempotencyKeyDocID("a", "bc", "k"))
	})
}

// TestNewRestIdempotencyKeyDoc: the stored fields, and expires_at one lifetime
// after first use (ADR-006 §10.2, §10.4).
func TestNewRestIdempotencyKeyDoc(t *testing.T) {
	now := time.Date(2026, 11, 29, 4, 0, 0, 0, time.UTC)
	key := firestore.IdempotencyKey{UserID: userA, Method: createChat, Key: idemA, RequestHash: []byte{1, 2, 3}}

	doc := firestore.NewRestIdempotencyKeyDoc(key, map[string]string{"chat_id": "c1"}, now)

	assert.Equal(t, userA, doc.UserID)
	assert.Equal(t, createChat, doc.Method)
	assert.Equal(t, idemA, doc.IdempotencyKey)
	assert.Equal(t, []byte{1, 2, 3}, doc.RequestHash)
	assert.Equal(t, map[string]string{"chat_id": "c1"}, doc.ResourceIDs)
	assert.Equal(t, now, doc.CreatedAt)
	assert.Equal(t, now.Add(24*time.Hour), doc.ExpiresAt)
}

// TestDecideIdempotencyKey is ADR-006 §10.4's transaction table, which also
// carries M1.4's replay (P2, P4) and conflict cases.
func TestDecideIdempotencyKey(t *testing.T) {
	now := time.Date(2026, 11, 29, 4, 0, 0, 0, time.UTC)
	hash := []byte("same body")
	live := &firestore.RestIdempotencyKeyDoc{RequestHash: hash, ExpiresAt: now.Add(time.Hour)}

	cases := []struct {
		name string
		doc  *firestore.RestIdempotencyKeyDoc
		hash []byte
		want firestore.KeyAction
	}{
		{"absent: run and create the key", nil, hash, firestore.KeyRun},
		{"unexpired, same request_hash: replay", live, hash, firestore.KeyReplay},
		{"unexpired, different request_hash: 409", live, []byte("other body"), firestore.KeyConflict},
		{"expired: treat as absent, overwrite the key",
			&firestore.RestIdempotencyKeyDoc{RequestHash: hash, ExpiresAt: now.Add(-time.Second)}, hash, firestore.KeyOverwrite},
		{"expires_at exactly now counts as expired (expires_at ≤ now)",
			&firestore.RestIdempotencyKeyDoc{RequestHash: hash, ExpiresAt: now}, hash, firestore.KeyOverwrite},
		{"expired with a different body is still just expired",
			&firestore.RestIdempotencyKeyDoc{RequestHash: hash, ExpiresAt: now.Add(-time.Hour)}, []byte("other"), firestore.KeyOverwrite},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			assert.Equal(t, tc.want, firestore.DecideIdempotencyKey(tc.doc, tc.hash, now))
		})
	}
}
