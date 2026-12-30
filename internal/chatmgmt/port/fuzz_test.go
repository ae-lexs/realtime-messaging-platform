package port

import (
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"google.golang.org/protobuf/encoding/protowire"
	"google.golang.org/protobuf/proto"

	messagingv1 "github.com/aelexs/realtime-messaging-platform/gen/messaging/v1"
)

// FuzzRequestHash: for both keyed methods' bodies, unknown fields never change
// the hash, and hashing doesn't modify the request (ADR-006 §10.4).
//
// The input is the body as a gRPC client sends it. The reference for "without
// its unknown fields" is the decoder's own DiscardUnknown, not clearUnknown.
func FuzzRequestHash(f *testing.F) {
	createChat, err := proto.Marshal(&messagingv1.CreateChatRequest{
		ChatType: messagingv1.ChatType_CHAT_TYPE_GROUP, Name: "team", MemberIds: []string{"a", "b"},
	})
	require.NoError(f, err)
	addMember, err := proto.Marshal(&messagingv1.AddMemberRequest{
		ChatId: "chat", UserId: "user", Role: messagingv1.MemberRole_MEMBER_ROLE_ADMIN,
	})
	require.NoError(f, err)
	unknown := protowire.AppendTag(nil, 999, protowire.BytesType)
	unknown = protowire.AppendString(unknown, "from a newer client")

	const isCreateChat, isAddMember = false, true
	f.Add(isCreateChat, createChat)
	f.Add(isCreateChat, append(unknown[:len(unknown):len(unknown)], createChat...))
	f.Add(isAddMember, addMember)
	f.Add(isAddMember, append(unknown[:len(unknown):len(unknown)], addMember...))

	f.Fuzz(func(t *testing.T, addMemberBody bool, body []byte) {
		var req, known proto.Message = &messagingv1.CreateChatRequest{}, &messagingv1.CreateChatRequest{}
		if addMemberBody {
			req, known = &messagingv1.AddMemberRequest{}, &messagingv1.AddMemberRequest{}
		}
		if err := proto.Unmarshal(body, req); err != nil {
			return // not a request: gRPC refuses it before any handler runs
		}
		require.NoError(t, proto.UnmarshalOptions{DiscardUnknown: true}.Unmarshal(body, known))
		before := proto.Clone(req)

		hash, err := requestHash(req)
		require.NoError(t, err)
		knownHash, err := requestHash(known)
		require.NoError(t, err)

		assert.Equal(t, knownHash, hash, "unknown fields changed the hash")
		assert.True(t, proto.Equal(before, req), "hashing modified the request")
	})
}
