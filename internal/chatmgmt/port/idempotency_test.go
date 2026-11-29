package port

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"google.golang.org/grpc"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/metadata"
	"google.golang.org/grpc/status"
	"google.golang.org/protobuf/encoding/protowire"

	messagingv1 "github.com/aelexs/realtime-messaging-platform/gen/messaging/v1"
	"github.com/aelexs/realtime-messaging-platform/internal/chatmgmt/app"
	"github.com/aelexs/realtime-messaging-platform/internal/domain"
)

const sampleUUIDv4 = "9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b14"

// TestRequestHash covers ADR-006 §10.4's request_hash: deterministic over the
// decoded message, sensitive to every field, blind to unknown fields.
func TestRequestHash(t *testing.T) {
	req := &messagingv1.CreateChatRequest{
		ChatType: messagingv1.ChatType_CHAT_TYPE_GROUP, Name: "team", MemberIds: []string{"a", "b"},
	}
	base, err := requestHash(req)
	require.NoError(t, err)
	require.Len(t, base, 32, "SHA-256")

	t.Run("same message, same hash", func(t *testing.T) {
		again, err := requestHash(&messagingv1.CreateChatRequest{
			ChatType: messagingv1.ChatType_CHAT_TYPE_GROUP, Name: "team", MemberIds: []string{"a", "b"},
		})
		require.NoError(t, err)
		assert.Equal(t, base, again)
	})

	t.Run("a different body, a different hash", func(t *testing.T) {
		other, err := requestHash(&messagingv1.CreateChatRequest{
			ChatType: messagingv1.ChatType_CHAT_TYPE_GROUP, Name: "team", MemberIds: []string{"a", "c"},
		})
		require.NoError(t, err)
		assert.NotEqual(t, base, other)
	})

	t.Run("member_ids order is part of the body (hashed as sent)", func(t *testing.T) {
		swapped, err := requestHash(&messagingv1.CreateChatRequest{
			ChatType: messagingv1.ChatType_CHAT_TYPE_GROUP, Name: "team", MemberIds: []string{"b", "a"},
		})
		require.NoError(t, err)
		assert.NotEqual(t, base, swapped)
	})

	t.Run("unknown fields are excluded, and the caller's message is untouched", func(t *testing.T) {
		withUnknown := &messagingv1.CreateChatRequest{
			ChatType: messagingv1.ChatType_CHAT_TYPE_GROUP, Name: "team", MemberIds: []string{"a", "b"},
		}
		unknown := protowire.AppendTag(nil, 999, protowire.VarintType)
		unknown = protowire.AppendVarint(unknown, 1)
		withUnknown.ProtoReflect().SetUnknown(unknown)

		hashed, err := requestHash(withUnknown)
		require.NoError(t, err)
		assert.Equal(t, base, hashed)
		assert.NotEmpty(t, withUnknown.ProtoReflect().GetUnknown(), "hashing must not mutate the request")
	})
}

func TestIdempotencyKeyFrom(t *testing.T) {
	req := &messagingv1.CreateChatRequest{ChatType: messagingv1.ChatType_CHAT_TYPE_GROUP, Name: "team"}
	method := messagingv1.ChatMgmtService_CreateChat_FullMethodName

	t.Run("no header: no key, and the request runs unprotected", func(t *testing.T) {
		key, err := idempotencyKeyFrom(context.Background(), method, req)
		require.NoError(t, err)
		assert.Nil(t, key)
	})

	t.Run("a valid UUIDv4 is carried with the method and the request hash", func(t *testing.T) {
		ctx := metadata.NewIncomingContext(context.Background(), metadata.Pairs("idempotency-key", sampleUUIDv4))
		key, err := idempotencyKeyFrom(ctx, method, req)
		require.NoError(t, err)
		require.NotNil(t, key)
		assert.Equal(t, sampleUUIDv4, key.Key)
		assert.Equal(t, method, key.Method)
		want, _ := requestHash(req)
		assert.Equal(t, want, key.RequestHash)
	})

	t.Run("anything but a UUIDv4 is a 400", func(t *testing.T) {
		ctx := metadata.NewIncomingContext(context.Background(), metadata.Pairs("idempotency-key", "abc123"))
		_, err := idempotencyKeyFrom(ctx, method, req)
		assert.ErrorIs(t, err, domain.ErrInvalidInput)
	})
}

// headerStream captures what a handler sends with grpc.SetHeader.
type headerStream struct{ header metadata.MD }

func (s *headerStream) Method() string { return "" }
func (s *headerStream) SetHeader(md metadata.MD) error {
	s.header = metadata.Join(s.header, md)
	return nil
}
func (s *headerStream) SendHeader(md metadata.MD) error { return s.SetHeader(md) }
func (s *headerStream) SetTrailer(metadata.MD) error    { return nil }

// replayService answers the two keyed methods; the rest are never called.
type replayService struct {
	chatService

	createResult *app.CreateChatResult
	member       *app.MemberRecord
	replayed     bool
	err          error
	gotKey       *app.IdempotencyKey
}

func (s *replayService) CreateChat(_ context.Context, p app.CreateChatParams) (*app.CreateChatResult, error) {
	s.gotKey = p.Key
	return s.createResult, s.err
}

func (s *replayService) AddMember(
	_ context.Context, _, _, _ string, _ domain.Role, key *app.IdempotencyKey,
) (*app.MemberRecord, bool, error) {
	s.gotKey = key
	return s.member, s.replayed, s.err
}

func handlerContext(withKey bool) (context.Context, *headerStream) {
	stream := &headerStream{}
	ctx := grpc.NewContextWithServerTransportStream(context.Background(), stream)
	ctx = context.WithValue(ctx, callerKey{}, Caller{UserID: domain.GenerateUserID().String()})
	if withKey {
		ctx = metadata.NewIncomingContext(ctx, metadata.Pairs("idempotency-key", sampleUUIDv4))
	}
	return ctx, stream
}

func TestCreateChatAnnouncesAReplay(t *testing.T) {
	now := time.Now()
	chat := app.ChatRecord{ChatID: domain.GenerateChatID().String(), ChatType: domain.ChatTypeGroup, CreatedAt: now, UpdatedAt: now}

	t.Run("replay: x-idempotent-replay is set and the key reached the service", func(t *testing.T) {
		svc := &replayService{createResult: &app.CreateChatResult{Chat: chat, Replayed: true}}
		ctx, stream := handlerContext(true)

		_, err := (&ChatHandler{svc: svc}).CreateChat(ctx, &messagingv1.CreateChatRequest{
			ChatType: messagingv1.ChatType_CHAT_TYPE_GROUP, Name: "team", MemberIds: []string{domain.GenerateUserID().String()},
		})

		require.NoError(t, err)
		require.NotNil(t, svc.gotKey)
		assert.Equal(t, messagingv1.ChatMgmtService_CreateChat_FullMethodName, svc.gotKey.Method)
		assert.Equal(t, []string{"true"}, stream.header.Get(ReplayMetadataKey))
	})

	t.Run("first creation: no replay metadata", func(t *testing.T) {
		svc := &replayService{createResult: &app.CreateChatResult{Chat: chat}}
		ctx, stream := handlerContext(true)

		_, err := (&ChatHandler{svc: svc}).CreateChat(ctx, &messagingv1.CreateChatRequest{
			ChatType: messagingv1.ChatType_CHAT_TYPE_GROUP, Name: "team",
		})

		require.NoError(t, err)
		assert.Empty(t, stream.header.Get(ReplayMetadataKey))
	})

	t.Run("an invalid key is refused before the service runs", func(t *testing.T) {
		svc := &replayService{createResult: &app.CreateChatResult{Chat: chat}}
		ctx, _ := handlerContext(false)
		ctx = metadata.NewIncomingContext(ctx, metadata.Pairs("idempotency-key", "not-a-uuid"))

		_, err := (&ChatHandler{svc: svc}).CreateChat(ctx, &messagingv1.CreateChatRequest{})

		assert.Equal(t, codes.InvalidArgument, status.Code(err))
		assert.Nil(t, svc.gotKey)
	})
}

func TestAddMemberAnnouncesAReplay(t *testing.T) {
	member := &app.MemberRecord{ChatID: domain.GenerateChatID().String(), UserID: domain.GenerateUserID().String(), Role: domain.RoleMember}

	t.Run("replay of an existing membership", func(t *testing.T) {
		svc := &replayService{member: member, replayed: true}
		ctx, stream := handlerContext(true)

		_, err := (&ChatHandler{svc: svc}).AddMember(ctx, &messagingv1.AddMemberRequest{ChatId: member.ChatID, UserId: member.UserID})

		require.NoError(t, err)
		require.NotNil(t, svc.gotKey)
		assert.Equal(t, messagingv1.ChatMgmtService_AddMember_FullMethodName, svc.gotKey.Method)
		assert.Equal(t, []string{"true"}, stream.header.Get(ReplayMetadataKey))
	})

	t.Run("replay of a since-removed member: 404, still a replay", func(t *testing.T) {
		svc := &replayService{err: errors.Join(domain.ErrNotFound, domain.ErrIdempotentReplay)}
		ctx, stream := handlerContext(true)

		_, err := (&ChatHandler{svc: svc}).AddMember(ctx, &messagingv1.AddMemberRequest{ChatId: member.ChatID, UserId: member.UserID})

		assert.Equal(t, codes.NotFound, status.Code(err))
		assert.Equal(t, []string{"true"}, stream.header.Get(ReplayMetadataKey))
	})
}
