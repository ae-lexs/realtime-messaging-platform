package server

import (
	"testing"

	"github.com/stretchr/testify/assert"
)

// FuzzClientRequestID: a UUID in the 36-character form comes back lower-cased,
// and anything else comes back empty (ADR-006 §1.4, #78 D2).
func FuzzClientRequestID(f *testing.F) {
	for _, seed := range []string{
		"550e8400-e29b-41d4-a716-446655440000",          // accepted
		"550E8400-E29B-41D4-A716-44665544ABCD",          // accepted: upper case
		"00000000-0000-0000-0000-000000000000",          // accepted: any version
		"",                                              // refused
		"{550e8400-e29b-41d4-a716-446655440000}",        // refused: braces
		"urn:uuid:550e8400-e29b-41d4-a716-446655440000", // refused: URN
		"550e8400e29b41d4a716446655440000",              // refused: no hyphens
		"550e8400e-29b-41d4-a716-446655440000",          // refused: hyphen misplaced
		"550e8400-e29b-41d4-a716-4466554\r\nx: 0",       // refused: header-hostile bytes
	} {
		f.Add(seed)
	}

	f.Fuzz(func(t *testing.T, v string) {
		assert.Equal(t, lowerUUID(v), clientRequestID(v), "input %q", v)
	})
}

// lowerUUID is the reference for FuzzClientRequestID, written from RFC 9562's
// text form and not from uuid.Parse: s lower-cased when it is 36 characters
// with hyphens at 8, 13, 18 and 23 and hex digits elsewhere, otherwise "".
func lowerUUID(s string) string {
	if len(s) != 36 {
		return ""
	}
	lower := []byte(s)
	for i, c := range lower {
		hyphenPlace := i == 8 || i == 13 || i == 18 || i == 23
		switch {
		case hyphenPlace && c == '-':
		case hyphenPlace:
			return ""
		case c >= '0' && c <= '9', c >= 'a' && c <= 'f':
		case c >= 'A' && c <= 'F':
			lower[i] = c - 'A' + 'a'
		default:
			return ""
		}
	}
	return string(lower)
}
