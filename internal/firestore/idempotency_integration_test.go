//go:build integration

// The M1.4 store gate: Idempotency-Key against a live Firestore database
// (docs/EXECUTION_PLAN.md M1.4, gate items 1-4; ADR-006 §10.4-§10.5).
//
// Gate 1 records WHICH mechanism resolved each losing racer, the RTM-04 C7
// discipline M1.3 applied to the direct-pair sentinel: a gate that accepts any
// refusal certifies a mechanism it may never fire.

package firestore_test

import (
	"context"
	"crypto/sha256"
	"sync"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/aelexs/realtime-messaging-platform/internal/domain"
	"github.com/aelexs/realtime-messaging-platform/internal/firestore"
)

const (
	gateCreateChat = "/messaging.v1.ChatMgmtService/CreateChat"
	gateAddMember  = "/messaging.v1.ChatMgmtService/AddMember"
	gateRacers     = 10
)

func gateKey(user domain.UserID, method, body string) firestore.IdempotencyKey {
	sum := sha256.Sum256([]byte(body))
	return firestore.IdempotencyKey{
		UserID: user.String(), Method: method, Key: domain.GenerateUserID().String(), RequestHash: sum[:],
	}
}

// Gate 1: N concurrent retries of one group CreateChat with the same key give
// exactly one group, and every loser is attributed to a mechanism.
func TestGateConcurrentSameKeyGroupCreatesMakeOneGroup(t *testing.T) {
	ctx := context.Background()
	f := newChatFixture(t)
	owner, member := domain.GenerateUserID(), domain.GenerateUserID()
	key := gateKey(owner, gateCreateChat, "group team")

	results := make([]firestore.GroupChatResult, gateRacers)
	errs := make([]error, gateRacers)
	var start, done sync.WaitGroup
	start.Add(1)
	done.Add(gateRacers)
	for i := range gateRacers {
		go func() {
			defer done.Done()
			start.Wait()
			results[i], errs[i] = f.tx.CreateGroup(ctx, firestore.GroupChatParams{
				ChatID: domain.GenerateChatID(), Name: "team", OwnerID: owner,
				MemberIDs: []domain.UserID{member}, Key: &key, Now: f.now,
			})
		}()
	}
	start.Done()
	done.Wait()

	created, fastPath, contention, alreadyExists := 0, 0, 0, 0
	for i := range gateRacers {
		require.NoError(t, errs[i], "racer %d", i)
		assert.Equal(t, results[0].Chat.ID, results[i].Chat.ID, "racer %d: one chat_id for everyone", i)
		switch {
		case !results[i].Replayed:
			created++
		case results[i].KeyCreateRefusals > 0:
			alreadyExists++
		case results[i].Attempts > 1:
			contention++
		default:
			fastPath++
		}
		t.Logf("racer %d: replayed=%t attempts=%d key_create_refusals=%d chat=%s",
			i, results[i].Replayed, results[i].Attempts, results[i].KeyCreateRefusals, results[i].Chat.ID)
	}
	t.Logf("mechanism: created=%d fast_path=%d contention=%d already_exists=%d", created, fastPath, contention, alreadyExists)

	assert.Equal(t, 1, created, "exactly one racer created the group")
	assert.Equal(t, gateRacers-1, fastPath+contention+alreadyExists, "every loser is attributed")

	owned, err := f.memberships.ListByUser(ctx, owner)
	require.NoError(t, err)
	assert.Len(t, owned, 1, "the owner holds exactly one group")
}

// Gate 2: the same key with a different body is 409 and writes nothing.
func TestGateSameKeyDifferentBodyIs409(t *testing.T) {
	ctx := context.Background()
	f := newChatFixture(t)
	owner, member := domain.GenerateUserID(), domain.GenerateUserID()
	key := gateKey(owner, gateCreateChat, "group team")

	_, err := f.tx.CreateGroup(ctx, firestore.GroupChatParams{
		ChatID: domain.GenerateChatID(), Name: "team", OwnerID: owner, MemberIDs: []domain.UserID{member}, Key: &key, Now: f.now,
	})
	require.NoError(t, err)

	other := key
	sum := sha256.Sum256([]byte("group renamed"))
	other.RequestHash = sum[:]
	_, err = f.tx.CreateGroup(ctx, firestore.GroupChatParams{
		ChatID: domain.GenerateChatID(), Name: "renamed", OwnerID: owner, MemberIDs: []domain.UserID{member}, Key: &other, Now: f.now,
	})
	require.ErrorIs(t, err, domain.ErrIdempotencyKeyReused)

	owned, err := f.memberships.ListByUser(ctx, owner)
	require.NoError(t, err)
	assert.Len(t, owned, 1, "no second chat")
}

// Gate 3: a key whose expires_at has passed, not yet collected by TTL, is
// treated as absent: a new operation commits and the key is overwritten.
func TestGateExpiredUncollectedKeyIsOverwritten(t *testing.T) {
	ctx := context.Background()
	f := newChatFixture(t)
	owner, member := domain.GenerateUserID(), domain.GenerateUserID()
	key := gateKey(owner, gateCreateChat, "group team")

	stale := firestore.NewRestIdempotencyKeyDoc(key, map[string]string{"chat_id": domain.GenerateChatID().String()},
		f.now.Add(-25*time.Hour))
	ref := liveClient(t).FS.Collection(firestore.CollectionRestIdempotencyKeys).
		Doc(firestore.IdempotencyKeyDocID(key.UserID, key.Method, key.Key))
	_, err := ref.Set(ctx, stale)
	require.NoError(t, err)

	result, err := f.tx.CreateGroup(ctx, firestore.GroupChatParams{
		ChatID: domain.GenerateChatID(), Name: "team", OwnerID: owner, MemberIDs: []domain.UserID{member}, Key: &key, Now: f.now,
	})
	require.NoError(t, err)
	assert.False(t, result.Replayed, "an expired key is absent: the operation ran")

	snapshot, err := ref.Get(ctx)
	require.NoError(t, err)
	var stored firestore.RestIdempotencyKeyDoc
	require.NoError(t, snapshot.DataTo(&stored))
	assert.Equal(t, result.Chat.ID, stored.ResourceIDs["chat_id"], "the key now points at the new chat")
	assert.True(t, stored.ExpiresAt.After(f.now), "and carries a fresh expiry")
}

// Gate 4: an AddMember replay returns the existing membership; after the
// member is removed, the replay is 404 and the member is not re-added.
func TestGateAddMemberReplayAndReplayAfterRemoval(t *testing.T) {
	ctx := context.Background()
	f := newChatFixture(t)
	chatID, owner := f.newGroup(ctx, t, 1)
	newcomer := domain.GenerateUserID()
	key := gateKey(owner, gateAddMember, "add newcomer")
	params := firestore.AddMemberParams{ChatID: chatID, UserID: newcomer, Role: domain.RoleMember, Key: &key, Now: f.now}

	first, err := f.tx.AddMemberWithKey(ctx, params)
	require.NoError(t, err)
	assert.False(t, first.Replayed)

	replay, err := f.tx.AddMemberWithKey(ctx, params)
	require.NoError(t, err, "a replay, not ALREADY_A_MEMBER")
	assert.True(t, replay.Replayed)
	assert.Equal(t, first.Membership.UserID, replay.Membership.UserID)

	require.NoError(t, f.tx.RemoveMember(ctx, chatID, newcomer, f.now))

	gone, err := f.tx.AddMemberWithKey(ctx, params)
	require.ErrorIs(t, err, domain.ErrNotFound)
	assert.ErrorIs(t, err, domain.ErrIdempotentReplay)
	assert.True(t, gone.Replayed)

	_, err = f.memberships.Get(ctx, chatID, newcomer)
	assert.ErrorIs(t, err, domain.ErrNotFound, "the replay never re-adds")
}
