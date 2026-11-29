package adapter

import (
	"context"
	"fmt"
	"time"

	"go.opentelemetry.io/otel/attribute"
	"go.opentelemetry.io/otel/codes"
	"go.opentelemetry.io/otel/trace"

	"github.com/aelexs/realtime-messaging-platform/internal/chatmgmt/app"
	"github.com/aelexs/realtime-messaging-platform/internal/domain"
	"github.com/aelexs/realtime-messaging-platform/internal/firestore"
)

// Compile-time checks: the adapter satisfies the ports the service defines.
var (
	_ app.ChatWriter = (*ChatWriter)(nil)
	_ app.ChatReader = (*ChatReader)(nil)
)

// ChatWriter performs chat writes through the store's transactions
// (ADR-016, ADR-023).
//
// Every method here is a thin translation: parse the service's string IDs into
// domain value objects, call one transaction, map the result back. The
// invariants live in internal/firestore, deliberately — this layer must not
// grow a second, weaker copy of them.
type ChatWriter struct {
	tx *firestore.ChatTx
}

// NewChatWriter creates a ChatWriter over the store's transaction writer.
func NewChatWriter(tx *firestore.ChatTx) *ChatWriter {
	return &ChatWriter{tx: tx}
}

// CreateDirect creates or returns the pair's direct chat, reporting whether it
// already existed (ADR-006 §4.1).
func (w *ChatWriter) CreateDirect(
	ctx context.Context, callerID, otherID string, key *app.IdempotencyKey, now time.Time,
) (app.ChatRecord, bool, error) {
	ctx, span := tracer.Start(ctx, "firestore.chat.create_direct")
	defer span.End()
	span.SetAttributes(
		attribute.String("db.system", "firestore"),
		attribute.String("db.collection", firestore.CollectionChats),
	)

	caller, err := domain.NewUserID(callerID)
	if err != nil {
		return app.ChatRecord{}, false, recordErr(span, fmt.Errorf("caller ID: %w", err))
	}
	other, err := domain.NewUserID(otherID)
	if err != nil {
		return app.ChatRecord{}, false, recordErr(span, fmt.Errorf("member ID: %w", err))
	}

	result, err := w.tx.CreateDirect(ctx, firestore.DirectChatParams{
		// A fresh ID per attempt; it is discarded if the pair already has a
		// chat, which is why generating it here costs nothing.
		ChatID: domain.GenerateChatID(),
		UserA:  caller,
		UserB:  other,
		Key:    toKey(key),
		Now:    now,
	})
	recordKeyOutcome(span, key, result.Replayed, result.Attempts, result.KeyCreateRefusals)
	if err != nil {
		return app.ChatRecord{}, result.Replayed, recordErr(span, err)
	}

	span.SetAttributes(attribute.Bool("chat.existing", result.Existing))
	return toChatRecord(result.Chat), result.Existing, nil
}

// CreateGroup creates a group chat with all of its memberships (ADR-006 §4.1).
func (w *ChatWriter) CreateGroup(
	ctx context.Context, ownerID, name string, memberIDs []string, key *app.IdempotencyKey, now time.Time,
) (app.ChatRecord, bool, error) {
	ctx, span := tracer.Start(ctx, "firestore.chat.create_group")
	defer span.End()
	span.SetAttributes(
		attribute.String("db.system", "firestore"),
		attribute.Int("chat.member_count", len(memberIDs)+1),
	)

	owner, err := domain.NewUserID(ownerID)
	if err != nil {
		return app.ChatRecord{}, false, recordErr(span, fmt.Errorf("owner ID: %w", err))
	}

	members := make([]domain.UserID, 0, len(memberIDs))
	for _, raw := range memberIDs {
		id, idErr := domain.NewUserID(raw)
		if idErr != nil {
			return app.ChatRecord{}, false, recordErr(span, fmt.Errorf("member ID: %w", idErr))
		}
		members = append(members, id)
	}

	result, err := w.tx.CreateGroup(ctx, firestore.GroupChatParams{
		ChatID:    domain.GenerateChatID(),
		Name:      name,
		OwnerID:   owner,
		MemberIDs: members,
		Key:       toKey(key),
		Now:       now,
	})
	recordKeyOutcome(span, key, result.Replayed, result.Attempts, result.KeyCreateRefusals)
	if err != nil {
		return app.ChatRecord{}, result.Replayed, recordErr(span, err)
	}

	return toChatRecord(result.Chat), result.Replayed, nil
}

// AddMember adds a user to a group chat (ADR-006 §4.5).
//
// The key is scoped to the authenticated caller, who is not the user being
// added, so the scope comes from the key itself (set by the port).
func (w *ChatWriter) AddMember(
	ctx context.Context, chatID, userID string, role domain.Role, key *app.IdempotencyKey, now time.Time,
) (app.MemberRecord, bool, error) {
	ctx, span := tracer.Start(ctx, "firestore.membership.add")
	defer span.End()
	span.SetAttributes(attribute.String("db.collection", firestore.CollectionMemberships))

	chat, user, err := parseIDs(chatID, userID)
	if err != nil {
		return app.MemberRecord{}, false, recordErr(span, err)
	}

	result, err := w.tx.AddMemberWithKey(ctx, firestore.AddMemberParams{
		ChatID: chat, UserID: user, Role: role, Key: toKey(key), Now: now,
	})
	recordKeyOutcome(span, key, result.Replayed, result.Attempts, result.KeyCreateRefusals)
	if err != nil {
		return app.MemberRecord{}, result.Replayed, recordErr(span, err)
	}

	return toMemberRecord(result.Membership), result.Replayed, nil
}

// RemoveMember removes a user from a group chat (ADR-006 §4.6).
func (w *ChatWriter) RemoveMember(ctx context.Context, chatID, userID string, now time.Time) error {
	ctx, span := tracer.Start(ctx, "firestore.membership.remove")
	defer span.End()
	span.SetAttributes(attribute.String("db.collection", firestore.CollectionMemberships))

	chat, user, err := parseIDs(chatID, userID)
	if err != nil {
		return recordErr(span, err)
	}

	if err := w.tx.RemoveMember(ctx, chat, user, now); err != nil {
		return recordErr(span, err)
	}
	return nil
}

// Leave removes the caller from a group chat (ADR-006 §4.8).
func (w *ChatWriter) Leave(ctx context.Context, chatID, userID string, now time.Time) error {
	ctx, span := tracer.Start(ctx, "firestore.membership.leave")
	defer span.End()
	span.SetAttributes(attribute.String("db.collection", firestore.CollectionMemberships))

	chat, user, err := parseIDs(chatID, userID)
	if err != nil {
		return recordErr(span, err)
	}

	if err := w.tx.Leave(ctx, chat, user, now); err != nil {
		return recordErr(span, err)
	}
	return nil
}

// SetRole changes a member's role (ADR-006 §4.7).
func (w *ChatWriter) SetRole(
	ctx context.Context, chatID, userID string, role domain.Role, now time.Time,
) (app.MemberRecord, error) {
	ctx, span := tracer.Start(ctx, "firestore.membership.set_role")
	defer span.End()
	span.SetAttributes(attribute.String("db.collection", firestore.CollectionMemberships))

	chat, user, err := parseIDs(chatID, userID)
	if err != nil {
		return app.MemberRecord{}, recordErr(span, err)
	}

	doc, err := w.tx.SetRole(ctx, chat, user, role, now)
	if err != nil {
		return app.MemberRecord{}, recordErr(span, err)
	}

	return toMemberRecord(doc), nil
}

// SetMute sets or clears a member's mute (ADR-006 §4.9, §4.10). A nil until
// clears it.
func (w *ChatWriter) SetMute(ctx context.Context, chatID, userID string, until *time.Time) error {
	ctx, span := tracer.Start(ctx, "firestore.membership.set_mute")
	defer span.End()
	span.SetAttributes(attribute.String("db.collection", firestore.CollectionMemberships))

	chat, user, err := parseIDs(chatID, userID)
	if err != nil {
		return recordErr(span, err)
	}

	if err := w.tx.SetMute(ctx, chat, user, until); err != nil {
		return recordErr(span, err)
	}
	return nil
}

// SetName renames a group chat (ADR-006 §4.4).
func (w *ChatWriter) SetName(ctx context.Context, chatID, name string, now time.Time) (app.ChatRecord, error) {
	ctx, span := tracer.Start(ctx, "firestore.chat.set_name")
	defer span.End()
	span.SetAttributes(attribute.String("db.collection", firestore.CollectionChats))

	id, err := domain.NewChatID(chatID)
	if err != nil {
		return app.ChatRecord{}, recordErr(span, fmt.Errorf("chat ID: %w", err))
	}

	doc, err := w.tx.SetName(ctx, id, name, now)
	if err != nil {
		return app.ChatRecord{}, recordErr(span, err)
	}

	return toChatRecord(doc), nil
}

// ChatReader reads chats and memberships from Firestore (ADR-023).
type ChatReader struct {
	chats       *firestore.Chats
	memberships *firestore.Memberships
}

// NewChatReader creates a ChatReader over the two collections.
func NewChatReader(chats *firestore.Chats, memberships *firestore.Memberships) *ChatReader {
	return &ChatReader{chats: chats, memberships: memberships}
}

// GetChat returns the chat, or domain.ErrNotFound.
func (r *ChatReader) GetChat(ctx context.Context, chatID string) (app.ChatRecord, error) {
	ctx, span := tracer.Start(ctx, "firestore.chat.get")
	defer span.End()
	span.SetAttributes(attribute.String("db.collection", firestore.CollectionChats))

	id, err := domain.NewChatID(chatID)
	if err != nil {
		return app.ChatRecord{}, recordErr(span, fmt.Errorf("chat ID: %w", err))
	}

	doc, err := r.chats.Get(ctx, id)
	if err != nil {
		return app.ChatRecord{}, recordErr(span, err)
	}

	return toChatRecord(doc), nil
}

// GetMembership answers "is this user in this chat?" as a point lookup, or
// domain.ErrNotFound (ADR-023's strongly consistent membership check).
func (r *ChatReader) GetMembership(ctx context.Context, chatID, userID string) (app.MemberRecord, error) {
	ctx, span := tracer.Start(ctx, "firestore.membership.get")
	defer span.End()
	span.SetAttributes(attribute.String("db.collection", firestore.CollectionMemberships))

	chat, user, err := parseIDs(chatID, userID)
	if err != nil {
		return app.MemberRecord{}, recordErr(span, err)
	}

	doc, err := r.memberships.Get(ctx, chat, user)
	if err != nil {
		return app.MemberRecord{}, recordErr(span, err)
	}

	return toMemberRecord(doc), nil
}

// ListMembers returns the chat's members.
func (r *ChatReader) ListMembers(ctx context.Context, chatID string) ([]app.MemberRecord, error) {
	ctx, span := tracer.Start(ctx, "firestore.membership.list_by_chat")
	defer span.End()

	id, err := domain.NewChatID(chatID)
	if err != nil {
		return nil, recordErr(span, fmt.Errorf("chat ID: %w", err))
	}

	docs, err := r.memberships.ListByChat(ctx, id)
	if err != nil {
		return nil, recordErr(span, err)
	}

	return toMemberRecords(docs), nil
}

// ListUserChats returns the memberships a user holds — the reverse direction,
// served by the same collection off an automatic index (ADR-023).
func (r *ChatReader) ListUserChats(ctx context.Context, userID string) ([]app.MemberRecord, error) {
	ctx, span := tracer.Start(ctx, "firestore.membership.list_by_user")
	defer span.End()

	id, err := domain.NewUserID(userID)
	if err != nil {
		return nil, recordErr(span, fmt.Errorf("user ID: %w", err))
	}

	docs, err := r.memberships.ListByUser(ctx, id)
	if err != nil {
		return nil, recordErr(span, err)
	}

	return toMemberRecords(docs), nil
}

// GetChats reads many chats in one round trip, keyed by chat ID. A chat that
// does not exist is absent from the map; ListChats logs and skips it.
func (r *ChatReader) GetChats(ctx context.Context, chatIDs []string) (map[string]app.ChatRecord, error) {
	ctx, span := tracer.Start(ctx, "firestore.chat.get_many")
	defer span.End()
	span.SetAttributes(
		attribute.String("db.collection", firestore.CollectionChats),
		attribute.Int("db.batch_size", len(chatIDs)),
	)

	ids := make([]domain.ChatID, 0, len(chatIDs))
	for _, chatID := range chatIDs {
		id, err := domain.NewChatID(chatID)
		if err != nil {
			return nil, recordErr(span, fmt.Errorf("chat ID: %w", err))
		}
		ids = append(ids, id)
	}

	docs, err := r.chats.GetMany(ctx, ids)
	if err != nil {
		return nil, recordErr(span, err)
	}

	records := make(map[string]app.ChatRecord, len(docs))
	for id, doc := range docs {
		records[id] = toChatRecord(doc)
	}
	return records, nil
}

func parseIDs(chatID, userID string) (domain.ChatID, domain.UserID, error) {
	chat, err := domain.NewChatID(chatID)
	if err != nil {
		return domain.ChatID{}, domain.UserID{}, fmt.Errorf("chat ID: %w", err)
	}
	user, err := domain.NewUserID(userID)
	if err != nil {
		return domain.ChatID{}, domain.UserID{}, fmt.Errorf("user ID: %w", err)
	}
	return chat, user, nil
}

func toChatRecord(doc firestore.ChatDoc) app.ChatRecord {
	return app.ChatRecord{
		ChatID:      doc.ID,
		ChatType:    domain.ChatType(doc.ChatType),
		Name:        doc.Name,
		CreatedBy:   doc.CreatedBy,
		MemberCount: doc.MemberCount,
		CreatedAt:   doc.CreatedAt,
		UpdatedAt:   doc.UpdatedAt,

		ParticipantIDs: doc.ParticipantIDs,
	}
}

func toMemberRecord(doc firestore.MembershipDoc) app.MemberRecord {
	return app.MemberRecord{
		ChatID:     doc.ChatID,
		UserID:     doc.UserID,
		Role:       domain.Role(doc.Role),
		JoinedAt:   doc.JoinedAt,
		MutedUntil: doc.MutedUntil,
	}
}

func toMemberRecords(docs []firestore.MembershipDoc) []app.MemberRecord {
	records := make([]app.MemberRecord, 0, len(docs))
	for _, doc := range docs {
		records = append(records, toMemberRecord(doc))
	}
	return records
}

// recordErr marks the span and returns the error unchanged, so every method
// above reports failures identically without four lines of ceremony each.
func recordErr(span trace.Span, err error) error {
	span.RecordError(err)
	span.SetStatus(codes.Error, err.Error())
	return err
}

// toKey maps the service's Idempotency-Key onto the store's; nil stays nil.
func toKey(key *app.IdempotencyKey) *firestore.IdempotencyKey {
	if key == nil {
		return nil
	}
	return &firestore.IdempotencyKey{
		UserID: key.UserID, Method: key.Method, Key: key.Key, RequestHash: key.RequestHash,
	}
}

// recordKeyOutcome puts a keyed write's outcome on its span. attempts > 1 is
// transaction contention, key_create_refusals > 0 a tx.Create refused with
// AlreadyExists: the two mechanisms the M1.4 gate tells apart (ADR-006 §10.4).
func recordKeyOutcome(span trace.Span, key *app.IdempotencyKey, replayed bool, attempts, refusals int) {
	if key == nil {
		return
	}
	span.SetAttributes(
		attribute.Bool("idempotency.replayed", replayed),
		attribute.Int("idempotency.attempts", attempts),
		attribute.Int("idempotency.key_create_refusals", refusals),
	)
}
