// Package requestid carries a request's ID (ADR-006 §1.4) in its context, so
// any layer can read the ID the HTTP middleware (internal/server) assigned
// without importing the server package.
package requestid

import "context"

// Header is the request and response header that carries the ID.
const Header = "X-Request-ID"

type ctxKey struct{}

// NewContext returns ctx carrying id.
func NewContext(ctx context.Context, id string) context.Context {
	return context.WithValue(ctx, ctxKey{}, id)
}

// FromContext returns the request ID in ctx, and whether there is one.
func FromContext(ctx context.Context) (string, bool) {
	id, ok := ctx.Value(ctxKey{}).(string)
	return id, ok && id != ""
}
