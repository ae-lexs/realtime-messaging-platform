package auth_test

import (
	"crypto/rand"
	"crypto/rsa"
	"encoding/json"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/aelexs/realtime-messaging-platform/internal/auth"
	"github.com/aelexs/realtime-messaging-platform/internal/domain/domaintest"
)

// FuzzValidateToken edits a token this process signed and validates the result.
// The validators return claims or an error, never both or neither, and any
// claims they return are the ones that were signed. The unchanged token is
// accepted.
//
// The arguments are the edit (cut bytes removed at position, insert put there),
// not a token: each fuzz worker is its own process with its own key, so a token
// stored as a seed would never be valid in a worker.
func FuzzValidateToken(f *testing.F) {
	const (
		keyID    = "fuzz-key"
		issuer   = "messaging-platform"
		audience = "messaging-api"
	)
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	require.NoError(f, err)

	issuedAt := time.Date(2026, 1, 15, 12, 0, 0, 0, time.UTC)
	signedClaims := auth.Claims{
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   "user_123",
			Issuer:    issuer,
			Audience:  jwt.ClaimStrings{audience},
			IssuedAt:  jwt.NewNumericDate(issuedAt),
			ExpiresAt: jwt.NewNumericDate(issuedAt.Add(time.Hour)),
			ID:        "jti_789",
		},
		SessionID: "sess_456",
		Scope:     "messaging",
	}
	unsigned := jwt.NewWithClaims(jwt.SigningMethodRS256, &signedClaims)
	unsigned.Header["kid"] = keyID
	token, err := unsigned.SignedString(key)
	require.NoError(f, err)
	wantClaims, err := json.Marshal(signedClaims)
	require.NoError(f, err)

	validatorAt := func(now time.Time) *auth.Validator {
		return auth.NewValidator(auth.ValidatorConfig{
			KeyStore: auth.NewStaticKeyStore(key, keyID),
			Issuer:   issuer,
			Audience: audience,
			Clock:    domaintest.NewFakeClock(now),
		})
	}
	beforeExpiry := validatorAt(issuedAt)
	afterExpiry := validatorAt(issuedAt.Add(2 * time.Hour))
	validations := []struct {
		name     string
		validate func(string) (*auth.Claims, error)
	}{
		{"ValidateAccessToken", beforeExpiry.ValidateAccessToken},
		{"ValidateIgnoreExpiry", beforeExpiry.ValidateIgnoreExpiry},
		{"ValidateIgnoreExpiry on an expired token", afterExpiry.ValidateIgnoreExpiry},
	}

	f.Add(uint(0), uint(0), "")                     // accepted: unchanged
	f.Add(uint(0), uint(1), "e")                    // accepted: a token's first byte is always 'e', so this is unchanged too
	f.Add(uint(0), uint(len(token)), "")            // refused: empty
	f.Add(uint(0), uint(len(token)), "a.b.c")       // refused: three segments, none of them a token's
	f.Add(uint(0), uint(1), "")                     // refused: header cut
	f.Add(uint(len(token)/2), uint(1), "")          // refused: a byte cut in the middle
	f.Add(uint(len(token)-20), uint(20), "")        // refused: signature cut short
	f.Add(uint(len(token)), uint(0), ".")           // refused: a fourth segment
	f.Add(uint(0), uint(0), "Bearer ")              // refused: the header's scheme left on
	f.Add(uint(0), uint(0), "eyJhbGciOiJub25lIn0.") // refused: an alg "none" header put in front

	f.Fuzz(func(t *testing.T, position, cut uint, insert string) {
		edited := splice(token, position, cut, insert)

		for _, v := range validations {
			claims, err := v.validate(edited)

			if err != nil {
				assert.Nil(t, claims, "%s: claims returned with an error", v.name)
				assert.NotEqual(t, token, edited, "%s: the unchanged token was refused: %v", v.name, err)
				continue
			}
			require.NotNil(t, claims, "%s: neither claims nor an error", v.name)
			// The claims are compared, not the token's text: base64url can spell
			// one signature in more than one way.
			gotClaims, err := json.Marshal(claims)
			require.NoError(t, err)
			assert.JSONEq(t, string(wantClaims), string(gotClaims), "%s: claims that were not signed", v.name)
		}
	})
}

// splice removes cut bytes of s at position and puts insert in their place. Any
// position and cut are brought into range, so every fuzz input is an edit.
func splice(s string, position, cut uint, insert string) string {
	length := uint(len(s))
	start := position % (length + 1)
	end := start + min(cut, length-start)
	return s[:start] + insert + s[end:]
}
