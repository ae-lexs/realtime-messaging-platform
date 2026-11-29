package app_test

import (
	"context"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/aelexs/realtime-messaging-platform/internal/chatmgmt/app"
	"github.com/aelexs/realtime-messaging-platform/internal/domain"
)

// These tests cover what the service owns in ADR-006 §10: handing the key to
// the store, reporting a replay, and reconstructing under the caller's current
// authorization. The key's transaction semantics (replay, 409, expiry,
// exactly-one under concurrency) live in internal/firestore: unit-tested in
// DecideIdempotencyKey and proven live in the M1.4 gate, not re-implemented in
// this fake (RTM-04 C4).

func testKey() *app.IdempotencyKey {
	return &app.IdempotencyKey{
		UserID:      domain.GenerateUserID().String(),
		Key:         "9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b14",
		Method:      "/messaging.v1.ChatMgmtService/CreateChat",
		RequestHash: []byte("hash"),
	}
}

func TestCreateGroupHandsTheKeyToTheStore(t *testing.T) {
	caller, member := domain.GenerateUserID().String(), domain.GenerateUserID().String()
	chatID := domain.GenerateChatID().String()
	writer := &fakeChatWriter{group: app.ChatRecord{ChatID: chatID, ChatType: domain.ChatTypeGroup}}
	svc := newChatService(writer, emptyReader(), &fakeUserStore{})
	key := testKey()

	result, err := svc.CreateChat(context.Background(), app.CreateChatParams{
		CallerID: caller, ChatType: domain.ChatTypeGroup, Name: "team", MemberIDs: []string{member}, Key: key,
	})

	require.NoError(t, err)
	assert.Same(t, key, writer.gotKey)
	assert.False(t, result.Replayed, "a first creation is not a replay")
}

func TestCreateGroupReplayIsReported(t *testing.T) {
	caller, member := domain.GenerateUserID().String(), domain.GenerateUserID().String()
	chatID := domain.GenerateChatID().String()
	reader := emptyReader()
	reader.memberships[chatID+"|"+caller] = app.MemberRecord{ChatID: chatID, UserID: caller, Role: domain.RoleOwner}
	writer := &fakeChatWriter{group: app.ChatRecord{ChatID: chatID, ChatType: domain.ChatTypeGroup}, replayed: true}
	svc := newChatService(writer, reader, &fakeUserStore{})

	result, err := svc.CreateChat(context.Background(), app.CreateChatParams{
		CallerID: caller, ChatType: domain.ChatTypeGroup, Name: "team", MemberIDs: []string{member}, Key: testKey(),
	})

	require.NoError(t, err)
	assert.True(t, result.Replayed)
	assert.Equal(t, chatID, result.Chat.ChatID, "the recorded chat, not a new one")
}

// A replay reconstructs under the caller's current read authorization
// (ADR-006 §10.4): an owner who has since left gets what any read would.
func TestCreateGroupReplayAfterTheCallerLostAccessIsForbidden(t *testing.T) {
	caller, member := domain.GenerateUserID().String(), domain.GenerateUserID().String()
	chatID := domain.GenerateChatID().String()
	writer := &fakeChatWriter{group: app.ChatRecord{ChatID: chatID, ChatType: domain.ChatTypeGroup}, replayed: true}
	svc := newChatService(writer, emptyReader(), &fakeUserStore{})

	_, err := svc.CreateChat(context.Background(), app.CreateChatParams{
		CallerID: caller, ChatType: domain.ChatTypeGroup, Name: "team", MemberIDs: []string{member}, Key: testKey(),
	})

	assert.ErrorIs(t, err, domain.ErrNotMember)
}

func TestCreateDirectHandsTheKeyToTheStoreAndReportsAnExistingChatAsAReplay(t *testing.T) {
	caller, other := domain.GenerateUserID().String(), domain.GenerateUserID().String()
	writer := &fakeChatWriter{direct: app.ChatRecord{ChatID: domain.GenerateChatID().String(), ChatType: domain.ChatTypeDirect}, existing: true}
	svc := newChatService(writer, emptyReader(), &fakeUserStore{})
	key := testKey()

	result, err := svc.CreateChat(context.Background(), app.CreateChatParams{
		CallerID: caller, ChatType: domain.ChatTypeDirect, MemberIDs: []string{other}, Key: key,
	})

	require.NoError(t, err)
	assert.Same(t, key, writer.gotKey)
	assert.True(t, result.Existing)
	assert.True(t, result.Replayed, "ADR-006 §10.5: a sentinel hit answers like a replay")
}

func TestAddMemberHandsTheKeyToTheStoreAndReportsAReplay(t *testing.T) {
	chatID, caller, target := domain.GenerateChatID().String(), domain.GenerateUserID().String(), domain.GenerateUserID().String()
	reader := emptyReader()
	reader.memberships[chatID+"|"+caller] = app.MemberRecord{ChatID: chatID, UserID: caller, Role: domain.RoleOwner}
	writer := &fakeChatWriter{member: app.MemberRecord{ChatID: chatID, UserID: target, Role: domain.RoleMember}, replayed: true}
	svc := newChatService(writer, reader, &fakeUserStore{})
	key := testKey()

	member, replayed, err := svc.AddMember(context.Background(), caller, chatID, target, domain.RoleMember, key)

	require.NoError(t, err)
	assert.Same(t, key, writer.gotKey)
	assert.True(t, replayed)
	assert.Equal(t, target, member.UserID)
}

// ADR-006 §10.3: only successes are recorded, so a refusal is returned as is,
// never as a replay, and its retry re-executes.
func TestAddMemberRefusalIsNotAReplay(t *testing.T) {
	chatID, caller, target := domain.GenerateChatID().String(), domain.GenerateUserID().String(), domain.GenerateUserID().String()
	reader := emptyReader()
	reader.memberships[chatID+"|"+caller] = app.MemberRecord{ChatID: chatID, UserID: caller, Role: domain.RoleOwner}
	writer := &fakeChatWriter{err: domain.ErrChatFull}
	svc := newChatService(writer, reader, &fakeUserStore{})

	_, replayed, err := svc.AddMember(context.Background(), caller, chatID, target, domain.RoleMember, testKey())

	assert.ErrorIs(t, err, domain.ErrChatFull)
	assert.False(t, replayed)
}
