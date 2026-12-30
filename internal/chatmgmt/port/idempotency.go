package port

import (
	"context"
	"crypto/sha256"
	"errors"
	"fmt"
	"net/http"

	"github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
	"google.golang.org/grpc"
	"google.golang.org/grpc/metadata"
	"google.golang.org/protobuf/proto"

	messagingv1 "github.com/aelexs/realtime-messaging-platform/gen/messaging/v1"
	"github.com/aelexs/realtime-messaging-platform/internal/chatmgmt/app"
	"github.com/aelexs/realtime-messaging-platform/internal/domain"
)

const (
	// IdempotencyKeyMetadataKey is the Idempotency-Key header as gRPC metadata.
	// The REST bridge forwards it (header_matcher.go); a gRPC client sends it
	// directly. Only CreateChat and AddMember read it (ADR-006 §10.1); on any
	// other method it is ignored (#40, D3).
	IdempotencyKeyMetadataKey = "idempotency-key"

	// ReplayMetadataKey is the response metadata that marks a replay (#40, D2).
	// The REST bridge exposes it as X-Idempotent-Replay (ADR-006 §10.3). It is
	// outside the proto contract, so buf breaking does not guard it; the
	// capability document records it instead.
	ReplayMetadataKey = "x-idempotent-replay"

	// replayHeader is ReplayMetadataKey as the REST response header.
	replayHeader = "X-Idempotent-Replay"
)

// idempotencyKeyFrom reads the request's Idempotency-Key. It returns nil when
// the request carried none, which runs unprotected (ADR-006 §10.4), and
// ErrInvalidInput (400) when the key is not a canonical UUIDv4. The caller's
// user ID, the rest of the scope, is set by the handler from the
// authenticated caller.
func idempotencyKeyFrom(ctx context.Context, method string, req proto.Message) (*app.IdempotencyKey, error) {
	md, ok := metadata.FromIncomingContext(ctx)
	if !ok {
		return nil, nil
	}
	values := md.Get(IdempotencyKeyMetadataKey)
	if len(values) == 0 {
		return nil, nil
	}
	if len(values) > 1 {
		return nil, fmt.Errorf("more than one Idempotency-Key: %w", domain.ErrInvalidInput)
	}
	if err := domain.ValidateIdempotencyKey(values[0]); err != nil {
		return nil, err
	}
	hash, err := requestHash(req)
	if err != nil {
		return nil, err
	}
	return &app.IdempotencyKey{Key: values[0], Method: method, RequestHash: hash}, nil
}

// requestHash is ADR-006 §10.4's request_hash: SHA-256 of the request's
// deterministic Protobuf encoding, taken on the decoded message so JSON
// whitespace and field order cannot cause a false conflict.
//
// Unknown fields are excluded. The REST bridge already discards them, but a
// gRPC caller's would otherwise change the hash. The message is cloned first,
// so the handler's request is not modified.
//
// Go guarantees the deterministic encoding only within one binary: a deploy
// between an original and its retry could rarely turn the retry into a false
// 409. ADR-006 v1.2 accepts that risk.
func requestHash(req proto.Message) ([]byte, error) {
	clone := proto.Clone(req)
	clearUnknown(clone)
	encoded, err := proto.MarshalOptions{Deterministic: true}.Marshal(clone)
	if err != nil {
		return nil, fmt.Errorf("hash request: %w", err)
	}
	sum := sha256.Sum256(encoded)
	return sum[:], nil
}

// clearUnknown drops unknown fields from m. CreateChatRequest and
// AddMemberRequest have no nested messages, so the top level is all there is.
// A nested message added later must be cleared here too, or its unknown
// fields would reach the hash.
func clearUnknown(m proto.Message) {
	m.ProtoReflect().SetUnknown(nil)
}

// announceReplay sets the replay response metadata. A failure to set a header
// is not a reason to fail a request whose outcome is already committed.
func announceReplay(ctx context.Context) {
	_ = grpc.SetHeader(ctx, metadata.Pairs(ReplayMetadataKey, "true"))
}

// isReplay reports whether a result or an error answers a replay.
func isReplay(replayed bool, err error) bool {
	return replayed || errors.Is(err, domain.ErrIdempotentReplay)
}

// OutgoingHeaderMatcher maps gRPC response metadata onto HTTP headers. The
// replay marker is exposed under its own name; everything else keeps
// grpc-gateway's default Grpc-Metadata- prefix.
func OutgoingHeaderMatcher(key string) (string, bool) {
	if key == ReplayMetadataKey {
		return replayHeader, true
	}
	return runtime.MetadataHeaderPrefix + key, true
}

// createdOnFirstCreation answers a first CreateChat or AddMember with 201
// Created (ADR-006 §4.1, §4.5). A replay, by key or by the direct-chat
// sentinel, keeps 200 with X-Idempotent-Replay (§10.3, §10.5). Every other
// response is untouched.
func createdOnFirstCreation(ctx context.Context, w http.ResponseWriter, resp proto.Message) error {
	switch resp.(type) {
	case *messagingv1.CreateChatResponse, *messagingv1.AddMemberResponse:
	default:
		return nil
	}
	if md, ok := runtime.ServerMetadataFromContext(ctx); ok && len(md.HeaderMD.Get(ReplayMetadataKey)) > 0 {
		return nil
	}
	w.WriteHeader(http.StatusCreated)
	return nil
}
