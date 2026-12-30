package domain_test

import (
	"strings"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/aelexs/realtime-messaging-platform/internal/domain"
)

// FuzzValidateIdempotencyKey: a key is accepted exactly when isUUIDv4 says it
// is one, and a refusal is ErrInvalidInput (ADR-006 §10.2, §10.4).
func FuzzValidateIdempotencyKey(f *testing.F) {
	for _, seed := range []string{
		"9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b14",          // accepted
		"9B2F6C1E-4A7D-4E3B-BF21-6D5C0A9E7B14",          // accepted: upper case
		"",                                              // refused
		"c232ab00-9414-11ec-b3c8-9f6bdeced846",          // refused: version 1
		"9b2f6c1e-4a7d-4e3b-cf21-6d5c0a9e7b14",          // refused: variant
		"9b2f6c1e4a7d4e3b8f216d5c0a9e7b14",              // refused: no hyphens
		"{9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b14}",        // refused: braces
		"urn:uuid:9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b14", // refused: URN
		"9b2f6c1e04a7d-4e3b-8f21-6d5c0a9e7b14",          // refused: a hyphen's place holds a digit
		"9b2f6c1e-4a7d-4e3b-8f21-6d5c0a9e7b1g",          // refused: not hex
	} {
		f.Add(seed)
	}

	f.Fuzz(func(t *testing.T, raw string) {
		err := domain.ValidateIdempotencyKey(raw)

		if isUUIDv4(raw) {
			assert.NoError(t, err, "%q is a UUIDv4", raw)
			return
		}
		assert.ErrorIs(t, err, domain.ErrInvalidInput, "%q is not a UUIDv4", raw)
	})
}

// isUUIDv4 is the reference for FuzzValidateIdempotencyKey, written from RFC
// 9562's text form and not from uuid.Parse: 36 characters, hyphens at 8, 13, 18
// and 23, hex digits elsewhere, version digit 4, variant digit 8, 9, a or b.
func isUUIDv4(s string) bool {
	if len(s) != 36 {
		return false
	}
	for i := range len(s) {
		allowed := "0123456789abcdefABCDEF"
		switch i {
		case 8, 13, 18, 23:
			allowed = "-"
		case 14:
			allowed = "4"
		case 19:
			allowed = "89abAB"
		}
		if strings.IndexByte(allowed, s[i]) < 0 {
			return false
		}
	}
	return true
}

// FuzzNewPhoneNumber: an accepted value is E.164 and is kept unchanged, and a
// refusal is ErrInvalidPhoneNumber. NewPhoneNumber is stricter than the format
// in one way, its own minimum of 7 digits (pinned by TestPhoneNumber, "too
// short"), so that is the only reason it may refuse an E.164 value.
func FuzzNewPhoneNumber(f *testing.F) {
	for _, seed := range []string{
		"+14155552671",      // accepted
		"+1234567",          // accepted: 7 digits, the code's minimum
		"+123456789012345",  // accepted: 15 digits, the maximum
		"+123456",           // refused: E.164, but under the code's minimum
		"",                  // refused
		"+",                 // refused: no digits
		"14155552671",       // refused: no plus
		"+0123456789",       // refused: leading zero
		"+1234567890123456", // refused: 16 digits
		"+14155552671\n",    // refused: trailing newline
		"+1415555267١",      // refused: a digit, but not an ASCII one
	} {
		f.Add(seed)
	}

	f.Fuzz(func(t *testing.T, raw string) {
		const codeMinimumDigits = 7

		phone, err := domain.NewPhoneNumber(raw)

		if err == nil {
			assert.True(t, isE164(raw), "accepted %q, which is not E.164", raw)
			assert.Equal(t, raw, phone.String(), "an accepted value is kept unchanged")
			return
		}
		require.ErrorIs(t, err, domain.ErrInvalidPhoneNumber)
		if isE164(raw) {
			digits := len(raw) - len("+")
			assert.Less(t, digits, codeMinimumDigits, "refused %q, which is E.164 and long enough", raw)
		}
	})
}

// isE164 is the reference for FuzzNewPhoneNumber, written from the E.164
// format and not from phone.go: a plus, then 1 to 15 digits, the first not zero.
func isE164(s string) bool {
	digits, hasPlus := strings.CutPrefix(s, "+")
	if !hasPlus || len(digits) < 1 || len(digits) > 15 || digits[0] == '0' {
		return false
	}
	for i := range len(digits) {
		if digits[i] < '0' || digits[i] > '9' {
			return false
		}
	}
	return true
}
