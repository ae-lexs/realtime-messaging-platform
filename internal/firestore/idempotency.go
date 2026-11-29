package firestore

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"time"

	"cloud.google.com/go/firestore"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/status"

	"github.com/aelexs/realtime-messaging-platform/internal/domain"
)

// IdempotencyKey is one request's Idempotency-Key with its scope (ADR-006
// §10.2, §10.4): the authenticated caller, the full gRPC method name and the
// client's UUIDv4, plus the hash of the decoded request that tells a retry from
// a reuse.
type IdempotencyKey struct {
	UserID      string
	Method      string
	Key         string
	RequestHash []byte
}

// DocID is the key's document ID in rest_idempotency_keys.
func (k IdempotencyKey) DocID() string { return IdempotencyKeyDocID(k.UserID, k.Method, k.Key) }

// IdempotencyKeyDocID is the lowercase hex SHA-256 of
// user_id ‖ 0x00 ‖ method ‖ 0x00 ‖ key (ADR-006 §10.4). The hash always
// satisfies Firestore's document-ID rules, whatever the inputs (the method
// contains "/", the key is client input), and has no monotonic prefix. The NUL
// separators keep two components from running together.
func IdempotencyKeyDocID(userID, method, key string) string {
	h := sha256.New()
	h.Write([]byte(userID))
	h.Write([]byte{0})
	h.Write([]byte(method))
	h.Write([]byte{0})
	h.Write([]byte(key))
	return hex.EncodeToString(h.Sum(nil))
}

// RestIdempotencyKeyDoc is a recorded Idempotency-Key outcome
// (`rest_idempotency_keys/{IdempotencyKeyDocID}`, ADR-006 §10.4). Only
// successful outcomes are written; a refused request leaves nothing.
type RestIdempotencyKeyDoc struct {
	UserID         string            `firestore:"user_id"`
	Method         string            `firestore:"method"`
	IdempotencyKey string            `firestore:"idempotency_key"`
	RequestHash    []byte            `firestore:"request_hash"`
	ResourceIDs    map[string]string `firestore:"resource_ids"`
	CreatedAt      time.Time         `firestore:"created_at"`

	// ExpiresAt carries the TTL policy (terraform/modules/firestore). TTL only
	// collects: DecideIdempotencyKey treats a key past it as absent, because
	// Firestore deletes expired documents typically within 24 hours and they
	// are still read until then.
	ExpiresAt time.Time `firestore:"expires_at"`
}

// NewRestIdempotencyKeyDoc records an outcome, expiring one
// domain.IdempotencyKeyLifetime after first use.
func NewRestIdempotencyKeyDoc(k IdempotencyKey, resourceIDs map[string]string, now time.Time) RestIdempotencyKeyDoc {
	return RestIdempotencyKeyDoc{
		UserID:         k.UserID,
		Method:         k.Method,
		IdempotencyKey: k.Key,
		RequestHash:    k.RequestHash,
		ResourceIDs:    resourceIDs,
		CreatedAt:      now,
		ExpiresAt:      now.Add(domain.IdempotencyKeyLifetime),
	}
}

// KeyAction is what a transaction does after reading its key document.
type KeyAction int

const (
	// KeyRun: no key document. Run the operation and tx.Create the key.
	KeyRun KeyAction = iota + 1
	// KeyOverwrite: the key expired but is not yet collected. Run the
	// operation and tx.Set the key; tx.Create would fail on the stale document
	// and lock the key out until TTL ran.
	KeyOverwrite
	// KeyReplay: same request, unexpired. Write nothing; report the recorded
	// outcome against current state.
	KeyReplay
	// KeyConflict: same key, different request, unexpired. 409, write nothing.
	KeyConflict
)

// DecideIdempotencyKey is ADR-006 §10.4's transaction table. doc is the key
// document read in the transaction, nil when absent. A key is expired when
// expires_at ≤ now.
func DecideIdempotencyKey(doc *RestIdempotencyKeyDoc, requestHash []byte, now time.Time) KeyAction {
	switch {
	case doc == nil:
		return KeyRun
	case !doc.ExpiresAt.After(now):
		return KeyOverwrite
	case bytes.Equal(doc.RequestHash, requestHash):
		return KeyReplay
	default:
		return KeyConflict
	}
}

// keyOutcome is what one keyed transaction observed, for the result types and
// for the M1.4 gate's mechanism attribution.
type keyOutcome struct {
	Replayed bool

	// Attempts counts invocations of the transaction function. More than one
	// means Firestore aborted and retried it: transaction contention.
	Attempts int

	// KeyCreateRefusals counts whole-transaction reruns after tx.Create on the
	// key was refused with AlreadyExists.
	KeyCreateRefusals int
}

// readKey reads the key document inside tx. It returns nil when the key is
// absent.
func (t *ChatTx) readKey(tx *firestore.Transaction, key IdempotencyKey) (*RestIdempotencyKeyDoc, error) {
	snapshot, err := tx.Get(t.keyRef(key))
	if status.Code(err) == codes.NotFound {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("firestore: read idempotency key: %w", err)
	}
	var doc RestIdempotencyKeyDoc
	if decodeErr := snapshot.DataTo(&doc); decodeErr != nil {
		return nil, fmt.Errorf("firestore: decode idempotency key: %w", decodeErr)
	}
	return &doc, nil
}

// beginKeyed reads the key at the start of a keyed transaction and decides
// it (ADR-006 §10.4). answered is true when the key settles the transaction by
// itself: a 409 (the returned error), or a replay, which replay performs and
// whose error is returned. Otherwise the operation runs, and finishKeyed
// records the key with the returned action. Without a key it always runs.
func (t *ChatTx) beginKeyed(
	tx *firestore.Transaction, key *IdempotencyKey, now time.Time, outcome *keyOutcome,
	replay func(*RestIdempotencyKeyDoc) error,
) (action KeyAction, answered bool, err error) {
	if key == nil {
		return KeyRun, false, nil
	}
	doc, err := t.readKey(tx, *key)
	if err != nil {
		return 0, true, err
	}
	action = DecideIdempotencyKey(doc, key.RequestHash, now)
	switch action {
	case KeyConflict:
		return action, true, errKeyReused(*key)
	case KeyReplay:
		outcome.Replayed = true
		return action, true, replay(doc)
	case KeyRun, KeyOverwrite:
		return action, false, nil
	}
	return action, false, nil
}

// finishKeyed records the key with the operation's outcome, in the same
// transaction, when the request carried one.
func (t *ChatTx) finishKeyed(
	tx *firestore.Transaction, key *IdempotencyKey, action KeyAction, resourceIDs map[string]string, now time.Time,
) error {
	if key == nil {
		return nil
	}
	return t.writeKey(tx, *key, action, resourceIDs, now)
}

// writeKey records a successful outcome: tx.Create for a new key, tx.Set for
// an expired one (ADR-006 §10.4).
func (t *ChatTx) writeKey(
	tx *firestore.Transaction, key IdempotencyKey, action KeyAction, resourceIDs map[string]string, now time.Time,
) error {
	doc := NewRestIdempotencyKeyDoc(key, resourceIDs, now)
	var err error
	if action == KeyOverwrite {
		err = tx.Set(t.keyRef(key), doc)
	} else {
		err = tx.Create(t.keyRef(key), doc)
	}
	if err != nil {
		return fmt.Errorf("firestore: record idempotency key: %w", err)
	}
	return nil
}

func (t *ChatTx) keyRef(key IdempotencyKey) *firestore.DocumentRef {
	return t.client.FS.Collection(CollectionRestIdempotencyKeys).Doc(key.DocID())
}

// errKeyReused is the 409 for a reused key, with nothing written.
func errKeyReused(key IdempotencyKey) error {
	return fmt.Errorf("firestore: idempotency key reused for %s with a different request: %w",
		key.Method, domain.ErrIdempotencyKeyReused)
}

// errReplayGone answers a replay whose recorded resource no longer exists:
// 404, marked as a replay, never re-executed (ADR-006 §10.4, v1.2).
func errReplayGone(what string) error {
	return fmt.Errorf("firestore: replayed %s no longer exists: %w: %w",
		what, domain.ErrNotFound, domain.ErrIdempotentReplay)
}

// runKeyed runs fn as a transaction and reruns it once if tx.Create on the key
// was refused with AlreadyExists, so the rerun reads the winner's key and
// replays (ADR-006 §10.4, "Concurrent retries with one key"). Without a key it
// is a plain transaction.
func (t *ChatTx) runKeyed(
	ctx context.Context, key *IdempotencyKey, outcome *keyOutcome,
	fn func(tx *firestore.Transaction) error,
) error {
	run := func() error {
		return t.client.runTransaction(ctx, func(_ context.Context, tx *firestore.Transaction) error {
			outcome.Attempts++
			outcome.Replayed = false
			return fn(tx)
		})
	}
	err := run()
	if key != nil && status.Code(err) == codes.AlreadyExists {
		outcome.KeyCreateRefusals++
		err = run()
	}
	return err
}
