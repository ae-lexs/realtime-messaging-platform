package domain

// Red-first proof for #87: a domain import of an adapter. arch-go must fail
// on the domain rule. Removed in the green commit.
import _ "github.com/aelexs/realtime-messaging-platform/internal/gateway/adapter"
